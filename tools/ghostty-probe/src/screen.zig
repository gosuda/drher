const std = @import("std");
const vt = @import("ghostty-vt");
const Writer = std.Io.Writer;
pub const max_cells: usize = 1 << 20;
const SnapshotError = Writer.Error || error{ MissingRow, MissingCluster, MissingHyperlink, HistoryLimitExceeded };

pub fn write(w: *Writer, s: *const vt.Screen) SnapshotError!void {
    if (s.pages.total_rows > max_cells / s.pages.cols) return error.HistoryLimitExceeded;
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
    var rows = s.pages.rowIterator(.right_down, .{ .screen = .{} }, null);
    for (0..history) |y| try writeRow(w, rows.next() orelse return error.MissingRow, y);
    for (0..s.pages.rows) |y| try writeRow(w, rows.next() orelse return error.MissingRow, y);
}

fn writeCharset(w: *Writer, state: vt.Screen.CharsetState) !void {
    const sets = state.charsets;
    try w.print("charset {s} {s} {s} {s} {s} {s} {s}\n", .{
        @tagName(sets.g0),  @tagName(sets.g1),  @tagName(sets.g2),                                      @tagName(sets.g3),
        @tagName(state.gl), @tagName(state.gr), if (state.single_shift) |slot| @tagName(slot) else "-",
    });
}

fn writeRow(w: *Writer, pin: vt.Pin, y: usize) !void {
    const page = pin.node.page();
    const row = pin.rowAndCell().row;
    try w.print("row {d} wrap={d} cont={d} {s}\n", .{
        y, @intFromBool(row.wrap), @intFromBool(row.wrap_continuation), @tagName(row.semantic_prompt),
    });
    for (page.getCells(row), 0..) |*cell, x| {
        try w.print("c {d} ", .{x});
        const cp = cell.codepoint();
        if (cp == 0) try w.writeByte('-') else try w.print("U+{X:0>4}", .{cp});
        if (cell.hasGrapheme()) {
            const cluster = page.lookupGrapheme(cell) orelse return error.MissingCluster;
            for (cluster) |extra| try w.print(",U+{X:0>4}", .{extra});
        }
        try w.print(" {s}", .{@tagName(cell.wide)});
        const style: vt.Style = if (cell.hasStyling()) page.styles.get(page.memory, cell.style_id).* else .{};
        try writeStyle(w, style, switch (cell.content_tag) {
            .bg_color_palette => .{ .palette = cell.content.color_palette.data },
            .bg_color_rgb => rgb: {
                const value = cell.content.color_rgb;
                break :rgb .{ .rgb = .{ .r = value.r, .g = value.g, .b = value.b } };
            },
            .codepoint, .codepoint_grapheme => style.bg_color.value(),
        });
        try w.writeByte(' ');
        if (cell.hyperlink) try writeLink(w, page, cell) else try w.writeByte('-');
        try w.print(" {d} {s} {d}\n", .{ @intFromBool(cell.protected), @tagName(cell.semantic_content), @backingInt(cell.content_tag) });
    }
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
