const std = @import("std");
const builtin = @import("builtin");
const vt = @import("ghostty-vt");
const input = vt.input;
const Writer = std.Io.Writer;
const Fields = std.mem.TokenIterator(u8, .scalar);
const Kind = enum { @"key-list", @"ptr-reset", key, mouse, paste, focus };

const EncodeError = Writer.Error || std.fmt.ParseIntError || std.fmt.ParseFloatError || error{
    ReadFailed,
    ExtraField,
    MissingField,
    InvalidTag,
    InvalidModifiers,
    InvalidLength,
    NoSpaceLeft,
    InvalidSize,
    InvalidPosition,
    InvalidHeldButtons,
    DarwinEncodeUnsupported,
};

const holdable_buttons: u16 = 0x0f0f;

const Pointer = struct {
    last: ?vt.Coordinate = null,
};

pub fn run(reader: *std.Io.Reader, out: *Writer) EncodeError!void {
    if (comptime builtin.target.os.tag.isDarwin()) {
        _ = .{ reader, out };
        return error.DarwinEncodeUnsupported;
    }
    var pointer: Pointer = .{};
    var spill: Writer.Allocating = .init(std.heap.page_allocator);
    defer spill.deinit();
    var encoded: Writer.Allocating = .init(std.heap.page_allocator);
    defer encoded.deinit();
    while (try nextLine(reader, &spill)) |line| {
        var fields = std.mem.tokenizeScalar(u8, line, ' ');
        const name = fields.next() orelse return error.MissingField;
        const kind = std.meta.stringToEnum(Kind, name) orelse return error.InvalidTag;
        encoded.clearRetainingCapacity();
        const w = &encoded.writer;
        switch (kind) {
            .@"key-list" => try writeKeyList(w),
            .@"ptr-reset" => pointer = .{},
            .key => try encodeKey(&fields, w, line),
            .mouse => try encodeMouse(&fields, w, &pointer),
            .paste => {
                const bracketed = try number(u1, &fields) != 0;
                try input.encodePasteWriter(w, try decode(&fields, line), .{ .bracketed = bracketed });
            },
            .focus => {
                const enabled = try number(u1, &fields) != 0;
                const gained = try number(u1, &fields) != 0;
                if (enabled) try input.encodeFocus(w, if (gained) .gained else .lost);
            },
        }
        if (fields.next() != null) return error.ExtraField;
        try out.print("{x}\n", .{encoded.written()});
        try out.flush();
    }
}

fn writeKeyList(w: *Writer) !void {
    for (std.enums.values(input.Key), 0..) |k, i| {
        if (i != 0) try w.writeByte(',');
        try w.print("{d}:{s}", .{ @backingInt(k), k.w3c() });
    }
}

fn nextLine(reader: *std.Io.Reader, spill: *Writer.Allocating) !?[]u8 {
    return reader.takeDelimiter('\n') catch |err| switch (err) {
        error.ReadFailed => return error.ReadFailed,
        error.StreamTooLong => {
            spill.clearRetainingCapacity();
            _ = try reader.streamDelimiterEnding(&spill.writer, '\n');
            if (reader.bufferedLen() != 0) reader.toss(1);
            return spill.written();
        },
    };
}

fn number(comptime T: type, f: *Fields) !T {
    const value = f.next() orelse return error.MissingField;
    for (value) |c| if (!std.ascii.isDigit(c)) return error.InvalidCharacter;
    return std.fmt.parseInt(T, value, 10);
}

fn tag(comptime T: type, f: *Fields) !T {
    const value = try number(u16, f);
    return std.enums.fromInt(T, value) orelse error.InvalidTag;
}

fn position(f: *Fields) !f32 {
    const field = f.next() orelse return error.MissingField;
    for (field) |c| switch (c) {
        '0'...'9', '.', '-', '+', 'e', 'E' => {},
        else => return error.InvalidPosition,
    };
    const value = try std.fmt.parseFloat(f32, field);
    if (!std.math.isFinite(value) or value < -65535 or value > 65535) return error.InvalidPosition;
    return value;
}

fn decode(f: *Fields, line: []u8) ![]const u8 {
    const field = f.next() orelse return error.MissingField;
    if (std.mem.eql(u8, field, "-")) return "";
    return std.fmt.hexToBytes(line, field);
}

fn modifiers(f: *Fields) !input.KeyMods {
    const bits = try number(u16, f);
    if (bits > 0x3ff) return error.InvalidModifiers;
    return @bitCast(bits);
}

fn encodeKey(f: *Fields, w: *Writer, line: []u8) !void {
    const modes = try number(u5, f);
    const level = try number(u2, f);
    if (level > 2) return error.InvalidTag;
    const flags = try number(u5, f);
    const key = try tag(input.Key, f);
    const action = try tag(input.KeyAction, f);
    const mods = try modifiers(f);
    const consumed = try modifiers(f);
    const composing = try number(u1, f) != 0;
    const unshifted = try number(u21, f);
    try input.encodeKey(w, .{
        .key = key,
        .action = action,
        .mods = mods,
        .consumed_mods = consumed,
        .composing = composing,
        .unshifted_codepoint = unshifted,
        .utf8 = try decode(f, line),
    }, .{
        .cursor_key_application = modes & 1 != 0,
        .keypad_key_application = modes & 2 != 0,
        .backarrow_key_mode = modes & 4 != 0,
        .ignore_keypad_with_numlock = modes & 8 != 0,
        .alt_esc_prefix = modes & 16 != 0,
        .modify_other_keys_state_2 = level == 2,
        .kitty_flags = @bitCast(flags),
    });
}

fn encodeMouse(f: *Fields, w: *Writer, pointer: *Pointer) !void {
    const tracking = try tag(@FieldType(input.MouseEncodeOptions, "event"), f);
    const format = try tag(@FieldType(input.MouseEncodeOptions, "format"), f);
    const width = try number(u16, f);
    const height = try number(u16, f);
    if (width == 0 or width > 1024 or height == 0 or height > 512) return error.InvalidSize;
    const held = try number(u16, f);
    if (held & ~holdable_buttons != 0) return error.InvalidHeldButtons;
    const action = try tag(input.MouseAction, f);
    const wire = try number(u8, f);
    const button: ?input.MouseButton = if (wire == 0) null else std.enums.fromInt(input.MouseButton, wire - 1) orelse return error.InvalidTag;
    const mods = try modifiers(f);
    const x = try position(f);
    const y = try position(f);
    const event: input.MouseEncodeEvent = .{
        .action = action,
        .button = button,
        .mods = mods,
        .pos = .{ .x = x, .y = y },
    };
    try input.encodeMouse(w, event, .{
        .event = tracking,
        .format = format,
        .size = .{
            .screen = .{ .width = width, .height = height },
            .cell = .{ .width = 1, .height = 1 },
            .padding = .{},
        },
        .any_button_pressed = held != 0,
        .last_cell = &pointer.last,
    });
}
