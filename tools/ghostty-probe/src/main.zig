const std = @import("std");
const vt = @import("ghostty-vt");
const screen = @import("screen.zig");
const encode = @import("encode.zig");
const Writer = std.Io.Writer;
const max_cells = screen.max_cells;
const max_reply_bytes = 8 << 20;

pub fn main(init: std.process.Init) u8 {
    run(init) catch |err| {
        const message: []const u8 = if (err == error.InvalidArguments)
            "usage: ghostty-probe COLS ROWS --grapheme=on|off | --encode"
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

fn run(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "--encode")) {
        var in_buffer: [16384]u8 = undefined;
        var out_buffer: [16384]u8 = undefined;
        var input = std.Io.File.stdin().reader(init.io, &in_buffer);
        var output = std.Io.File.stdout().writer(init.io, &out_buffer);
        return encode.run(&input.interface, &output.interface);
    }
    if (args.len != 4) return error.InvalidArguments;
    const cols = try dimension(args[1]);
    const rows = try dimension(args[2]);
    if (@as(u32, cols) * rows > max_cells) return error.InvalidArguments;
    const cluster = std.mem.eql(u8, args[3], "--grapheme=on");
    if (!cluster and !std.mem.eql(u8, args[3], "--grapheme=off")) return error.InvalidArguments;

    const alloc = init.gpa;
    var probe: Probe = .{
        .terminal = try .init(init.io, alloc, .{
            .cols = cols,
            .rows = rows,
            .max_scrollback_bytes = 0,
            .kitty_image_storage_limit = 0,
        }),
        .replies = .init(alloc),
    };
    defer probe.terminal.deinit(alloc);
    defer probe.replies.deinit();
    const t = &probe.terminal;
    t.modes.setDefault(.grapheme_cluster, cluster);
    var suffix: Writer.Allocating = .init(alloc);
    defer suffix.deinit();
    try probe.feed(init.io, alloc, &suffix.writer);
    if (@as(u32, t.cols) * t.rows > max_cells) return error.FinalGridTooLarge;

    var buffer: [16384]u8 = undefined;
    var out = std.Io.File.stdout().writer(init.io, &buffer);
    const w = &out.interface;
    try writeHeader(w, t, suffix.written());
    try screen.write(w, t.screens.active);
    const other: vt.ScreenSet.Key = if (t.screens.active_key == .primary) .alternate else .primary;
    if (t.screens.get(other)) |s| {
        try w.print("other {s}\n", .{@tagName(other)});
        try screen.write(w, s);
    } else try w.writeAll("other -\n");
    try w.writeAll(probe.replies.written());
    try w.flush();
}

const Probe = struct {
    terminal: vt.Terminal,
    replies: Writer.Allocating,
    count: usize = 0,
    overflow: bool = false,

    fn reply(handler: *vt.TerminalStream.Handler, data: []const u8) void {
        const self: *Probe = @fieldParentPtr("terminal", handler.terminal);
        const remaining = max_reply_bytes - self.replies.writer.end;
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
        self.count += 1;
    }

    fn feed(self: *Probe, io: std.Io, alloc: std.mem.Allocator, suffix: *Writer) !void {
        var handler = self.terminal.vtHandler();
        handler.effects.write_pty = &reply;
        handler.terminfo_name = "xterm-256color";
        var stream: vt.TerminalStream = .init(.{
            .handler = handler,
            .allocator = alloc,
            .continuation_max_bytes = 1 << 20,
        });
        defer stream.deinit();
        var input = std.Io.File.stdin().reader(io, &.{});
        var block: [16384]u8 = undefined;
        while (true) {
            const n = try input.interface.readSliceShort(&block);
            if (n == 0) return stream.writeContinuation(suffix);
            for (block[0..n]) |byte| {
                stream.next(byte);
                if (self.overflow) return error.ReplyLimitExceeded;
                if (stream.handler.semantic_failure) return error.TerminalUpdateFailed;
            }
        }
    }
};

fn writeHeader(w: *Writer, t: *const vt.Terminal, suffix: []const u8) !void {
    try w.print("v5\ndim {d} {d}\nscreen {s}\n", .{ t.cols, t.rows, @tagName(t.screens.active_key) });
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
