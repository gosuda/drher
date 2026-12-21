const std = @import("std");
const vt = @import("ghostty-vt");
const Writer = std.Io.Writer;
pub const max_cells: usize = 1 << 20;
/// A script dump repeats identical rows by reference, so it bounds rows, not cells.
pub const max_script_rows: usize = 1 << 14;
const SnapshotError = Writer.Error || error{ MissingRow, MissingCluster, MissingHyperlink, HistoryLimitExceeded };

pub const Format = enum { full, script };

pub fn write(w: *Writer, s: *const vt.Screen, format: Format) SnapshotError!void {
    const limit = if (format == .script) max_script_rows else max_cells / s.pages.cols;
    if (s.pages.total_rows > limit) return error.HistoryLimitExceeded;
    const c = s.cursor;
    try w.print("cursor {d} {d} {s} {d} {d}\nprotection {s}\npen", .{
        c.y, c.x, @tagName(c.cursor_style), @intFromBool(c.pending_wrap), @intFromBool(c.protected), @tagName(s.protected_mode),
    });
    try writeStyle(w, c.style, c.style.bg_color.value());
    try w.print("\nlink {d} ", .{c.hyperlink_implicit_id});
    if (c.hyperlink) |link| {
        switch (link.id) {
            .implicit => |id| try w.print("i{d}", .{id}),
            .explicit => |id| try w.print("e{x}", .{id}),
        }
        try w.print(":{x}", .{link.uri});
    } else try w.writeByte('-');
    try w.writeAll("\nkitty");
    var stack = s.kitty_keyboard;
    for (0..stack.flags.len) |_| {
        try w.print(" {d}", .{stack.current().int()});
        stack.pop(1);
    }
    try w.print("\nprompt {d} {s} {d} ", .{
        @intFromBool(s.semantic_prompt.seen), @tagName(c.semantic_content), @intFromBool(c.semantic_content_clear_eol),
    });
    switch (s.semantic_prompt.click) {
        .none => try w.writeAll("none\n"),
        .click_events => |events| try w.print("{s}\n", .{@tagName(events)}),
        .cl => |click| try w.print("{s}\n", .{@tagName(click)}),
    }
    try writeCharset(w, s.charset);
    if (s.saved_cursor) |saved| {
        try w.print("saved {d} {d} {d} {d} {d}\npen", .{
            saved.y, saved.x, @intFromBool(saved.pending_wrap), @intFromBool(saved.protected), @intFromBool(saved.origin),
        });
        try writeStyle(w, saved.style, saved.style.bg_color.value());
        try w.writeByte('\n');
        try writeCharset(w, saved.charset);
    } else try w.writeAll("saved -\n");
    const history = s.pages.total_rows - s.pages.rows;
    try w.print("history {d}\n", .{history});
    if (format == .script) {
        // The backing pages: rows, then the capacity (rows, columns, styles,
        // grapheme bytes, string bytes, hyperlink bytes, hyperlink cells),
        // then the table usage that PageList.growCapacity reads, then the
        // dead styles and hyperlinks the sets have not deleted (their ids
        // below next_id that no cell uses).
        try w.writeAll("pages");
        var node = s.pages.pages.first;
        while (node) |n| : (node = n.next) {
            const cap = n.capacity();
            const page = n.page();
            const u = page.usage();
            const dead_styles = @as(usize, page.styles.next_id) - 1 - page.styles.living;
            const dead_links = @as(usize, page.hyperlink_set.next_id) - 1 - page.hyperlink_set.living;
            try w.print(" {d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}/{d}", .{
                n.rows(),            cap.rows,             cap.cols,             cap.styles,    cap.grapheme_bytes,
                cap.string_bytes,    cap.hyperlink_bytes,  cap.hyperlink_cells,  u.styles.used, u.grapheme_bytes.used,
                u.string_bytes.used, u.hyperlink_set.used, u.hyperlink_map.used, dead_styles,   dead_links,
            });
        }
        try w.writeByte('\n');
    }
    var rows = s.pages.rowIterator(.right_down, .{ .screen = .{} }, null);
    for ([_]usize{ history, s.pages.rows }) |count| {
        var previous: ?WrittenRow = null;
        for (0..count) |y| {
            const pin = rows.next() orelse return error.MissingRow;
            const written = try writeRow(w, pin, y, previous, format);
            if (format == .script) previous = written;
        }
    }
}

fn writeCharset(w: *Writer, state: vt.Screen.CharsetState) !void {
    const sets = state.charsets;
    try w.print("charset {s} {s} {s} {s} {s} {s} {s}\n", .{
        @tagName(sets.g0),  @tagName(sets.g1),  @tagName(sets.g2),                                      @tagName(sets.g3),
        @tagName(state.gl), @tagName(state.gr), if (state.single_shift) |slot| @tagName(slot) else "-",
    });
}

const WrittenRow = struct {
    pin: vt.Pin,
    storage: enum { plain, styled, indirect } = .plain,

    fn include(self: *WrittenRow, cell: *const vt.Cell) void {
        if (cell.hyperlink or cell.hasGrapheme()) {
            self.storage = .indirect;
        } else if (self.storage == .plain and cell.hasStyling()) {
            self.storage = .styled;
        }
    }

    fn repeats(self: WrittenRow, pin: vt.Pin, cells: []const vt.Cell) bool {
        if (self.storage == .indirect) return false;
        if (self.storage == .styled and self.pin.node != pin.node) return false;
        const last = self.pin.node.page().getCells(self.pin.rowAndCell().row);
        return std.mem.eql(u8, std.mem.sliceAsBytes(cells), std.mem.sliceAsBytes(last));
    }
};

fn writeRow(w: *Writer, pin: vt.Pin, y: usize, previous: ?WrittenRow, format: Format) !WrittenRow {
    const page = pin.node.page();
    const row = pin.rowAndCell().row;
    try w.print("row {d} wrap={d} cont={d} {s}\n", .{
        y, @intFromBool(row.wrap), @intFromBool(row.wrap_continuation), @tagName(row.semantic_prompt),
    });
    const cells = page.getCells(row);
    if (previous) |prev| {
        if (prev.repeats(pin, cells)) {
            try w.writeAll("same-cells\n");
            return .{ .pin = pin, .storage = prev.storage };
        }
    }
    var written: WrittenRow = .{ .pin = pin };
    var x: usize = 0;
    while (x < cells.len) {
        const cell = &cells[x];
        written.include(cell);
        try w.print("c {d} ", .{x});
        try writeGlyph(w, page, cell);
        try w.print(" {s}", .{@tagName(cell.wide)});
        try writeCellStyle(w, page, cell);
        try w.writeByte(' ');
        if (cell.hyperlink) try writeLink(w, page, cell) else try w.writeByte('-');
        try w.print(" {d} {s} {d}\n", .{ @intFromBool(cell.protected), @tagName(cell.semantic_content), @backingInt(cell.content_tag) });
        const start = x;
        x += 1;
        if (format == .script and !cell.hyperlink and !cell.hasGrapheme() and cell.wide == .narrow) {
            while (x < cells.len and std.mem.eql(u8, std.mem.asBytes(cell), std.mem.asBytes(&cells[x]))) x += 1;
            if (x - start > 1) try w.print("repeat-cells {d} {d}\n", .{ start, x - start });
        }
    }
    return written;
}

fn writeGlyph(w: *Writer, page: *const vt.Page, cell: *const vt.Cell) !void {
    const cp = cell.codepoint();
    if (cp == 0) try w.writeByte('-') else try w.print("U+{X:0>4}", .{cp});
    if (!cell.hasGrapheme()) return;
    const cluster = page.lookupGrapheme(cell) orelse return error.MissingCluster;
    for (cluster) |extra| try w.print(",U+{X:0>4}", .{extra});
}

fn writeCellStyle(w: *Writer, page: *const vt.Page, cell: *const vt.Cell) !void {
    const style: vt.Style = if (cell.hasStyling()) page.styles.get(page.memory, cell.style_id).* else .{};
    try writeStyle(w, style, switch (cell.content_tag) {
        .bg_color_palette => .{ .palette = cell.content.color_palette.data },
        .bg_color_rgb => rgb: {
            const value = cell.content.color_rgb;
            break :rgb .{ .rgb = .{ .r = value.r, .g = value.g, .b = value.b } };
        },
        .codepoint, .codepoint_grapheme => style.bg_color.value(),
    });
}

fn writeLink(w: *Writer, page: *const vt.Page, cell: *const vt.Cell) !void {
    const key = page.lookupHyperlink(cell) orelse return error.MissingHyperlink;
    const link = page.hyperlink_set.get(page.memory, key);
    switch (link.id) {
        .implicit => |id| try w.print("i{d}", .{id}),
        .explicit => |id| try w.print("e{x}", .{id.slice(page.memory)}),
    }
    try w.print(":{x}", .{link.uri.slice(page.memory)});
}

fn writeStyle(w: *Writer, style: vt.Style, background: vt.Style.Color.Value) !void {
    for ([_]vt.Style.Color.Value{ style.fg_color.value(), background, style.underline_color.value() }) |color| {
        try w.writeByte(' ');
        switch (color) {
            .none => try w.writeByte('-'),
            .palette => |index| try w.print("p{d}", .{index}),
            .rgb => |rgb| try writeRGB(w, rgb),
        }
    }
    const f = style.flags;
    const flags = [_]bool{ f.bold, f.italic, f.faint, f.blink, f.inverse, f.invisible, f.strikethrough, f.overline };
    try w.writeByte(' ');
    for (flags, "BIFKRHSO") |set, code| try w.writeByte(if (set) code else '-');
    try w.print("u{d}", .{@backingInt(f.underline)});
}

pub fn writeRGB(w: *Writer, rgb: vt.color.RGB) Writer.Error!void {
    try w.print("#{x:0>2}{x:0>2}{x:0>2}", .{ rgb.r, rgb.g, rgb.b });
}
