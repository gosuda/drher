const std = @import("std");
const ghostty_vt = @import("ghostty-vt");
const vt = ghostty_vt;
const screen = @import("screen.zig");
const encode = @import("encode.zig");
const Writer = std.Io.Writer;
const max_cells = screen.max_cells;
const max_reply_bytes = 8 << 20;
const rows_flag = "--history-rows=";
const cells_flag = "--history-cells=";

pub fn main(init: std.process.Init) u8 {
    run(init) catch |err| {
        const message: []const u8 = if (err == error.InvalidArguments)
            "usage: ghostty-probe COLS ROWS --grapheme=on|off | --script [--history-rows=N --history-cells=M] | --encode | --pages"
        else if (err == error.ReadFailed)
            "cannot read standard input"
        else
            @errorName(err);
        std.debug.print("ghostty-probe: {s}\n", .{message});
        return 1;
    };
    return 0;
}

fn dimension(text: []const u8) !u16 {
    for (text) |c| if (!std.ascii.isDigit(c)) return error.InvalidArguments;
    const value = std.fmt.parseInt(u16, text, 10) catch return error.InvalidArguments;
    if (value == 0) return error.InvalidArguments;
    return value;
}

/// The history cap: the newest min(rows, cells / cols) physical rows stay.
const HistoryCaps = struct {
    rows: usize = 0,
    cells: usize = 0,
};

fn historyCaps(args: []const []const u8) !HistoryCaps {
    var caps: HistoryCaps = .{};
    for (args) |arg| {
        if (std.mem.startsWith(u8, arg, rows_flag)) {
            caps.rows = try amount(arg[rows_flag.len..]);
        } else if (std.mem.startsWith(u8, arg, cells_flag)) {
            caps.cells = try amount(arg[cells_flag.len..]);
        } else return error.InvalidArguments;
    }
    if ((caps.rows == 0) != (caps.cells == 0)) return error.InvalidArguments;
    return caps;
}

fn amount(text: []const u8) !usize {
    for (text) |c| if (!std.ascii.isDigit(c)) return error.InvalidArguments;
    if (text.len == 0 or text[0] == '0') return error.InvalidArguments;
    return std.fmt.parseInt(usize, text, 10) catch return error.InvalidArguments;
}

fn readSize(input: *std.Io.Reader) !?vt.Terminal.Resize {
    var pair: [4]u8 = undefined;
    const n = try input.readSliceShort(&pair);
    if (n == 0) return null;
    if (n != pair.len) return error.TruncatedSize;
    const cols = std.mem.readInt(u16, pair[0..2], .little);
    const rows = std.mem.readInt(u16, pair[2..4], .little);
    if (cols == 0 or rows == 0 or @as(u32, cols) * rows > max_cells) return error.InvalidArguments;
    return .{ .cols = cols, .rows = rows };
}

fn run(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    var in_buffer: [16384]u8 = undefined;
    var out_buffer: [16384]u8 = undefined;
    var input = std.Io.File.stdin().reader(init.io, &in_buffer);
    var output = std.Io.File.stdout().writer(init.io, &out_buffer);
    const w = &output.interface;
    if (args.len >= 2 and std.mem.eql(u8, args[1], "--script")) {
        const caps = try historyCaps(args[2..]);
        while (try readSize(&input.interface)) |size| {
            try runCase(init, &input.interface, w, .{ .size = size, .script = true, .history = caps });
        }
        return;
    }
    if (args.len == 2 and std.mem.eql(u8, args[1], "--encode")) return encode.run(&input.interface, w);
    if (args.len == 2 and std.mem.eql(u8, args[1], "--pages")) return pageTable(&input.interface, w);
    if (args.len != 4) return error.InvalidArguments;
    const cols = try dimension(args[1]);
    const rows = try dimension(args[2]);
    if (@as(u32, cols) * rows > max_cells) return error.InvalidArguments;
    const cluster = std.mem.eql(u8, args[3], "--grapheme=on");
    if (!cluster and !std.mem.eql(u8, args[3], "--grapheme=off")) return error.InvalidArguments;
    try runCase(init, &input.interface, w, .{ .size = .{ .cols = cols, .rows = rows }, .cluster = cluster });
    try w.flush();
}

/// Prints the rows a standard Ghostty page holds at each width and the byte
/// size of that page, then the rows such a page gets when a fixed-width
/// resize clones it to another width, then the table sizes for counts. Each
/// line of standard input names a capacity (columns, rows, styles, grapheme
/// bytes, string bytes, hyperlink bytes, hyperlink cells); the probe prints
/// its layout. vt rebuilds the same arithmetic.
fn pageTable(input: *std.Io.Reader, w: *Writer) !void {
    const standard = vt.page.std_capacity;
    try w.print("m {d} {d}\n", .{ vt.Page.MetaLayout.init(standard).total_size, vt.Page.MetaLayout.alignment });
    try w.print("x {d} {d} {d} {d} {d}\n", .{
        std.math.maxInt(@FieldType(vt.page.Capacity, "styles")),       std.math.maxInt(@FieldType(vt.page.Capacity, "grapheme_bytes")),
        std.math.maxInt(@FieldType(vt.page.Capacity, "string_bytes")), std.math.maxInt(@FieldType(vt.page.Capacity, "hyperlink_bytes")),
        vt.size.max_page_size,
    });
    for (1..1025) |cols| {
        const cap = try standard.adjust(.{ .cols = @intCast(cols) });
        try w.print("r {d} {d} {d}\n", .{ cols, cap.rows, vt.Page.layout(cap).total_size });
    }
    for ([_]u16{ 1, 2, 3, 4, 5, 7, 12, 80, 132, 215, 333, 512, 533, 700, 1019, 1024 }) |from| {
        const cap = try standard.adjust(.{ .cols = from });
        for (1..1025) |cols| {
            const clone = try cap.adjust(.{ .cols = @intCast(cols) });
            try w.print("a {d} {d} {d}\n", .{ from, cols, clone.rows });
        }
    }
    const Styles = @FieldType(vt.Page, "styles");
    for (0..4097) |n| try w.print("f {d} {d} {d}\n", .{ n, Styles.capacityForCount(n), vt.Page.hyperlinkBytesForCount(n) });
    const std_size = vt.Page.layout(standard).total_size;
    while (try input.takeDelimiter('\n')) |line| {
        var fields = std.mem.tokenizeScalar(u8, line, ' ');
        var v: [7]u64 = undefined;
        for (&v) |*field| {
            const text = fields.next() orelse return error.InvalidArguments;
            field.* = std.fmt.parseInt(u64, text, 10) catch return error.InvalidArguments;
        }
        const cap: vt.page.Capacity = .{
            .cols = std.math.cast(@FieldType(vt.page.Capacity, "cols"), v[0]) orelse return error.InvalidArguments,
            .rows = std.math.cast(@FieldType(vt.page.Capacity, "rows"), v[1]) orelse return error.InvalidArguments,
            .styles = std.math.cast(@FieldType(vt.page.Capacity, "styles"), v[2]) orelse return error.InvalidArguments,
            .grapheme_bytes = std.math.cast(@FieldType(vt.page.Capacity, "grapheme_bytes"), v[3]) orelse return error.InvalidArguments,
            .string_bytes = std.math.cast(@FieldType(vt.page.Capacity, "string_bytes"), v[4]) orelse return error.InvalidArguments,
            .hyperlink_bytes = std.math.cast(@FieldType(vt.page.Capacity, "hyperlink_bytes"), v[5]) orelse return error.InvalidArguments,
            .hyperlink_cells = std.math.cast(@FieldType(vt.page.Capacity, "hyperlink_cells"), v[6]) orelse return error.InvalidArguments,
        };
        const meta = vt.Page.MetaLayout.init(cap);
        const fitted: usize = if (cap.fitRows(std_size)) |f| f.rows else 0;
        try w.print("q {d} {d} {d} {d} {d} {d} {d} {d} {d} {d} {d} {d} {d}\n", .{
            vt.Page.layout(cap).total_size,    meta.total_size,                       meta.styles_layout.total_size,
            meta.styles_layout.cap,            meta.grapheme_alloc_layout.total_size, meta.grapheme_map_layout.total_size,
            meta.grapheme_map_layout.capacity, meta.string_alloc_layout.total_size,   meta.hyperlink_set_layout.total_size,
            meta.hyperlink_set_layout.cap,     meta.hyperlink_map_layout.total_size,  meta.hyperlink_map_layout.capacity,
            fitted,
        });
    }
    try w.flush();
}

const Options = struct {
    size: vt.Terminal.Resize,
    script: bool = false,
    cluster: bool = false,
    history: HistoryCaps = .{},
};

fn runCase(init: std.process.Init, input: *std.Io.Reader, w: *Writer, opts: Options) !void {
    const alloc = init.gpa;
    var probe: Probe = .{
        // A capped script keeps its whole primary history: the probe evicts
        // with Ghostty's own eraseHistory, so the reference holds the eviction.
        .terminal = try .init(init.io, alloc, .{
            .cols = opts.size.cols,
            .rows = opts.size.rows,
            .max_scrollback_bytes = if (opts.script) null else 0,
            .kitty_image_storage_limit = 0,
        }),
        .replies = .init(alloc),
        .history = opts.history,
    };
    defer probe.terminal.deinit(alloc);
    defer probe.replies.deinit();
    const t = &probe.terminal;
    t.modes.setDefault(.grapheme_cluster, opts.cluster);
    var stream = probe.stream(alloc, opts);
    defer stream.deinit();
    if (opts.script) return probe.steps(input, w, &stream);
    try probe.feed(input, &stream, null);
    try probe.snapshot(w, &stream, .full);
}

/// Watch feeds the Ghostty handler and acts around the decoded actions that
/// reflow, erase history or reset. The probe then trims where vt trims.
const Watch = struct {
    inner: ghostty_vt.TerminalStream.Handler,
    probe: *Probe,
    script: bool,

    pub fn deinit(self: *Watch) void {
        self.inner.deinit();
    }

    pub fn vtPrintAscii(self: *Watch, bytes: []const u8) void {
        self.inner.vtPrintAscii(bytes);
    }

    pub fn vt(self: *Watch, comptime action: ghostty_vt.StreamAction.Tag, value: ghostty_vt.StreamAction.Value(action)) void {
        if (!self.script) return self.inner.vt(action, value);
        switch (action) {
            .set_mode, .reset_mode, .restore_mode => self.changeMode(action, value),
            .full_reset, .erase_display_scrollback => self.eraseHistory(action, value),
            .erase_display_scroll_complete => {
                if (self.probe.terminal.screens.active_key == .alternate) self.probe.ensureGuard() catch {
                    self.probe.pruned = true;
                };
                self.inner.vt(action, value);
            },
            .print,
            .print_slice,
            .print_repeat,
            .bell,
            .backspace,
            .horizontal_tab,
            .horizontal_tab_back,
            .linefeed,
            .carriage_return,
            .enquiry,
            .invoke_charset,
            .configure_charset,
            .cursor_up,
            .cursor_down,
            .cursor_left,
            .cursor_right,
            .cursor_col,
            .cursor_row,
            .cursor_col_relative,
            .cursor_row_relative,
            .cursor_pos,
            .cursor_style,
            .erase_display_below,
            .erase_display_above,
            .erase_display_complete,
            .erase_line_right,
            .erase_line_left,
            .erase_line_complete,
            .erase_line_right_unless_pending_wrap,
            .delete_chars,
            .erase_chars,
            .insert_lines,
            .insert_blanks,
            .delete_lines,
            .insert_columns,
            .delete_columns,
            .scroll_up,
            .scroll_down,
            .tab_clear_current,
            .tab_clear_all,
            .tab_set,
            .tab_reset,
            .index,
            .next_line,
            .reverse_index,
            .back_index,
            .forward_index,
            .save_mode,
            .request_mode,
            .request_mode_unknown,
            .soft_reset,
            .top_and_bottom_margin,
            .left_and_right_margin,
            .left_and_right_margin_ambiguous,
            .save_cursor,
            .restore_cursor,
            .modify_key_format,
            .modify_key_query,
            .mouse_shift_capture,
            .protected_mode_off,
            .protected_mode_iso,
            .protected_mode_dec,
            .size_report,
            .title_push,
            .title_pop,
            .xtversion,
            .device_attributes,
            .device_status,
            .kitty_keyboard_query,
            .kitty_keyboard_push,
            .kitty_keyboard_pop,
            .kitty_keyboard_set,
            .kitty_keyboard_set_or,
            .kitty_keyboard_set_not,
            .dcs_hook,
            .dcs_put,
            .dcs_unhook,
            .apc_start,
            .apc_end,
            .apc_put,
            .apc_put_slice,
            .start_hyperlink,
            .end_hyperlink,
            .active_status_display,
            .decaln,
            .window_title,
            .report_pwd,
            .show_desktop_notification,
            .progress_report,
            .clipboard_contents,
            .mouse_shape,
            .mouse_shape_reset,
            .set_attributes,
            .kitty_color_report,
            .color_operation,
            .semantic_prompt,
            .kitty_clipboard,
            .kitty_dnd,
            .resize_window,
            .osc_unknown,
            .request_xt_checksum,
            .xt_checksum_extension,
            .program_status,
            => self.inner.vt(action, value),
        }
    }

    fn changeMode(self: *Watch, comptime action: ghostty_vt.StreamAction.Tag, value: ghostty_vt.StreamAction.Value(action)) void {
        const reflow = value.mode == .@"132_column";
        if (reflow) self.probe.settle();
        self.inner.vt(action, value);
        if (reflow) {
            self.probe.resized();
            self.probe.settle();
        }
        if (action == .set_mode or action == .restore_mode) self.probe.ensureGuard() catch {
            self.probe.pruned = true;
        };
    }

    fn eraseHistory(self: *Watch, comptime action: ghostty_vt.StreamAction.Tag, value: ghostty_vt.StreamAction.Value(action)) void {
        self.probe.noteGarbage();
        self.inner.vt(action, value);
        self.probe.epoch += 1;
        if (action == .full_reset) {
            self.probe.guard = null;
        } else if (self.probe.terminal.screens.active_key == .alternate) {
            if (self.probe.guard) |g| g.garbage = false;
        }
    }
};

const Probe = struct {
    terminal: vt.Terminal,
    replies: Writer.Allocating,
    count: usize = 0,
    total_reply_bytes: usize = 0,
    overflow: bool = false,
    history: HistoryCaps = .{},
    trim: usize = 0,
    epoch: usize = 0,
    pruned: bool = false,

    /// A tracked pin on the first row of the alternate page list. Ghostty
    /// marks it garbage when it prunes a page by its own page policy.
    guard: ?*vt.Pin = null,

    fn reply(handler: *vt.TerminalStream.Handler, data: []const u8) void {
        const self: *Probe = @fieldParentPtr("terminal", handler.terminal);
        const remaining = max_reply_bytes - self.total_reply_bytes;
        const overhead = std.fmt.count("reply {d} \n", .{self.count});
        if (overhead > remaining or data.len > (remaining - overhead) / 2) {
            self.overflow = true;
            handler.effects.write_pty = null;
            return;
        }
        self.replies.writer.print("reply {d} {x}\n", .{ self.count, data }) catch {
            handler.semantic_failure = true;
            return;
        };
        self.total_reply_bytes += overhead + data.len * 2;
        self.count += 1;
    }

    fn attributes(_: *vt.TerminalStream.Handler) vt.device_attributes.Attributes {
        return .{};
    }

    fn version(_: *vt.TerminalStream.Handler) []const u8 {
        return "drher";
    }

    fn stream(self: *Probe, alloc: std.mem.Allocator, opts: Options) vt.Stream(Watch) {
        var handler = self.terminal.vtHandler();
        handler.effects.write_pty = &reply;
        handler.terminfo_name = "xterm-256color";
        if (opts.script) {
            handler.effects.device_attributes = &attributes;
            handler.effects.xtversion = &version;
        }
        return .init(.{
            .handler = .{ .inner = handler, .probe = self, .script = opts.script },
            .allocator = alloc,
            .continuation_max_bytes = 1 << 20,
        });
    }

    fn snapshot(self: *Probe, w: *Writer, parser: *vt.Stream(Watch), format: screen.Format) !void {
        const t = &self.terminal;
        var suffix: Writer.Allocating = .init(t.gpa());
        defer suffix.deinit();
        if (format == .full) try parser.writeContinuation(&suffix.writer);
        if (@as(u32, t.cols) * t.rows > max_cells) return error.FinalGridTooLarge;
        try self.writeHeader(w, suffix.written(), format);
        try screen.write(w, t.screens.active, format);
        const other: vt.ScreenSet.Key = if (t.screens.active_key == .primary) .alternate else .primary;
        if (t.screens.get(other)) |s| {
            try w.print("other {s}\n", .{@tagName(other)});
            try screen.write(w, s, format);
        } else try w.writeAll("other -\n");
        try w.writeAll(self.replies.written());
    }

    fn steps(self: *Probe, input: *std.Io.Reader, w: *Writer, parser: *vt.Stream(Watch)) !void {
        var first = true;
        while (true) {
            const n = try input.takeInt(u32, .little);
            self.trim = 0;
            self.pruned = false;
            try self.ensureGuard();
            switch (n) {
                0 => if (!first) return,
                std.math.maxInt(u32) => {
                    const size = try readSize(input) orelse return error.TruncatedSize;
                    const ambiguous = self.mayPruneAlternate(size);
                    try self.terminal.resize(self.terminal.gpa(), size);
                    self.resized();
                    if (ambiguous) self.pruned = true;
                },
                else => try self.feed(input, parser, n),
            }
            self.settle();
            try self.snapshot(w, parser, .script);
            self.replies.clearRetainingCapacity();
            self.count = 0;
            try w.writeByte(0);
            try w.flush();
            if (n == 0) return;
            first = false;
        }
    }

    fn feed(self: *Probe, input: *std.Io.Reader, parser: *vt.Stream(Watch), length: ?u32) !void {
        var block: [16384]u8 = undefined;
        var remaining: usize = length orelse std.math.maxInt(usize);
        while (remaining != 0) {
            const n = try input.readSliceShort(block[0..@min(remaining, block.len)]);
            if (n == 0) {
                if (length != null) return error.TruncatedFeed;
                return;
            }
            remaining -= n;
            try self.feedBlock(parser, block[0..n]);
        }
    }

    fn feedBlock(self: *Probe, parser: *vt.Stream(Watch), bytes: []const u8) !void {
        for (bytes) |byte| {
            parser.next(byte);
            if (self.overflow) return error.ReplyLimitExceeded;
            if (parser.handler.inner.semantic_failure) return error.TerminalUpdateFailed;
            self.settle();
        }
    }

    /// Reports a page Ghostty pruned by its own policy, then drops the oldest
    /// history rows above the cap on both pages. The probe settles after each
    /// decoded action and before a reflow, so a multi-row action (REP, SU,
    /// ED 22) appends all of its rows before the trim, as vt orders its pages.
    fn settle(self: *Probe) void {
        if (self.history.rows == 0) return;
        self.noteGarbage();
        for ([_]vt.ScreenSet.Key{ .primary, .alternate }) |key| {
            if (self.terminal.screens.get(key)) |s| self.trimHistory(s);
        }
    }

    fn trimHistory(self: *Probe, s: *vt.Screen) void {
        const pages = &s.pages;
        const cap = @min(self.history.rows, self.history.cells / @as(usize, pages.cols));
        const excess = pages.total_rows -| pages.rows -| cap;
        if (excess == 0) return;
        var left = excess;
        // Erasing takes only a page at the front of the list. When the bound
        // sits in a later page, the first page is all history.
        while (left > 0) {
            const first = pages.pages.first.?;
            const bound = pages.pin(.{ .history = .{ .y = @intCast(left - 1) } }).?;
            if (bound.node == first) {
                s.eraseHistory(.{ .history = .{ .y = @intCast(left - 1) } });
                break;
            }
            const rows = first.rows();
            s.eraseHistory(.{ .history = .{ .y = @intCast(rows - 1) } });
            left -= rows;
        }
        self.trim += excess;
        if (self.terminal.screens.get(.alternate) == s) if (self.guard) |g| {
            g.garbage = false;
        };
    }

    fn ensureGuard(self: *Probe) !void {
        if (self.guard != null or self.history.rows == 0) return;
        const alt = self.terminal.screens.get(.alternate) orelse return;
        self.guard = try alt.pages.trackPin(alt.pages.getTopLeft(.screen));
    }

    fn noteGarbage(self: *Probe) void {
        if (self.guard) |g| if (g.garbage) {
            self.pruned = true;
        };
    }

    /// A resize erases the alternate history, so its pins are garbage for a
    /// known reason.
    fn resized(self: *Probe) void {
        if (self.terminal.screens.get(.alternate) == null) self.guard = null;
        if (self.guard) |g| g.garbage = false;
    }

    /// Ghostty prunes an alternate page by its own policy during a resize only
    /// when the rows grow without pulling history and grow() takes a new page
    /// at the byte limit. The resize then erases the alternate history, which
    /// marks the guard in the same way, so the prune is not visible afterwards.
    /// Such a resize is rejected before it runs.
    fn mayPruneAlternate(self: *Probe, size: vt.Terminal.Resize) bool {
        if (self.history.rows == 0) return false;
        const alt = self.terminal.screens.get(.alternate) orelse return false;
        const pages = &alt.pages;
        if (size.rows <= pages.rows or pages.total_rows == pages.rows) return false;
        if (self.terminal.flags.resize_pull_scrollback and alt.cursor.y + 1 >= pages.rows) return false;
        const last = pages.pages.last.?;
        if (pages.pages.first != last) return true;
        if (size.rows - pages.rows > last.capacity().rows - last.rows()) return true;
        if (size.cols <= pages.cols) return false;
        const wide = last.capacity().adjust(.{ .cols = size.cols }) catch return true;
        return pages.total_rows > wide.rows;
    }

    fn writeHeader(self: *Probe, w: *Writer, suffix: []const u8, format: screen.Format) !void {
        const t = &self.terminal;
        try w.print("v5\ndim {d} {d}\nscreen {s}\n", .{ t.cols, t.rows, @tagName(t.screens.active_key) });
        if (format == .script) try w.print("trim {d}\nepoch {d}\npruned {d}\n", .{ self.trim, self.epoch, @intFromBool(self.pruned) });
        try writeBytes(w, "title", t.getTitle() orelse "");
        try writeBytes(w, "directory", t.getPwd() orelse "");
        try writeBytes(w, "continuation", suffix);
        try writeModes(w, "modes", t.modes.values);
        try writeModes(w, "saved-modes", t.modes.saved);
        try writeModes(w, "default-modes", t.modes.default);
        const f = t.flags;
        try w.print("input {s} {s} {d} {s} {s} {d}\n", .{
            @tagName(f.mouse_event),         @tagName(f.mouse_format), @intFromBool(f.modify_other_keys_2),
            @tagName(f.mouse_shift_capture), @tagName(t.mouse_shape),  @intFromBool(f.focused),
        });
        try w.print("core {s} {d} {s} {d} {s} {s}\n", .{
            @tagName(t.status_display),        t.previous_char orelse 0,         @tagName(f.shell_redraws_prompt),
            @intFromBool(t.cursor.is_default), @tagName(t.cursor.default_style), if (t.cursor.default_blink) |blink| if (blink) "1" else "0" else "-",
        });
        const region = t.scrolling_region;
        try w.print("margins {d} {d} {d} {d}\ntabs ", .{ region.top, region.bottom, region.left, region.right });
        for (0..t.cols) |x| try w.writeByte(if (t.tabstops.get(x)) '1' else '0');
        try w.writeAll("\ncolors");
        for ([_]?vt.color.RGB{ t.colors.foreground.get(), t.colors.background.get(), t.colors.cursor.get() }) |rgb| {
            try w.writeByte(' ');
            if (rgb) |value| try screen.writeRGB(w, value) else try w.writeByte('-');
        }
        try w.writeAll("\npalette");
        var overrides = t.colors.palette.mask.iterator(.{});
        while (overrides.next()) |i| {
            try w.print(" {d}:", .{i});
            try screen.writeRGB(w, t.colors.palette.current[i]);
        }
        try w.writeByte('\n');
    }
};

fn writeBytes(w: *Writer, name: []const u8, bytes: []const u8) !void {
    if (bytes.len == 0) return w.print("{s} -\n", .{name});
    try w.print("{s} {x}\n", .{ name, bytes });
}

fn writeModes(w: *Writer, name: []const u8, values: vt.ModePacked) !void {
    const modes: vt.modes.ModeState = .{ .values = values };
    try w.writeAll(name);
    for (std.enums.values(vt.Mode)) |mode| {
        if (!modes.get(mode)) continue;
        const tag = vt.modes.ModeTag.fromMode(mode);
        try w.print(" {s}{d}", .{ if (tag.ansi) "a" else "d", tag.value });
    }
    try w.writeByte('\n');
}
