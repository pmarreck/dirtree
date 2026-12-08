const std = @import("std");

pub const Mouse = struct { x: usize, y: usize, button: Button };
pub const Button = enum { left, right, wheel_up, wheel_down };
pub const Event = union(enum) {
    quit,
    escape,
    up,
    down,
    left,
    right,
    page_up,
    page_down,
    home,
    end,
    enter,
    menu,
    mouse: Mouse,
};

/// Bounded incremental decoder. A partial CSI sequence never becomes an action
/// on its own; the adapter supplies an idle event to disambiguate Escape.
pub const Decoder = struct {
    state: enum { ground, escape, ss3, csi, discard, paste } = .ground,
    buf: [48]u8 = undefined,
    len: usize = 0,

    pub fn timeout(self: *Decoder) ?Event {
        if (self.state != .escape) return null;
        self.state = .ground;
        return .escape;
    }

    pub fn feed(self: *Decoder, byte: u8) ?Event {
        switch (self.state) {
            .ground => return switch (byte) {
                0x1b => blk: {
                    self.state = .escape;
                    break :blk null;
                },
                'q', 3 => .quit,
                '\r', '\n' => .enter,
                'm' => .menu,
                else => null,
            },
            .escape => {
                self.state = switch (byte) {
                    '[' => .csi,
                    'O' => .ss3,
                    else => .ground,
                };
                self.len = 0;
                return null;
            },
            .ss3 => {
                self.state = .ground;
                return key(byte);
            },
            .discard => {
                if (byte >= 0x40 and byte <= 0x7e) self.state = .ground;
                return null;
            },
            .paste => {
                const end = "\x1b[201~";
                if (byte == end[self.len]) {
                    self.len += 1;
                    if (self.len == end.len) self.state = .ground;
                } else {
                    self.len = if (byte == 27) 1 else 0;
                }
                return null;
            },
            .csi => {
                if (byte >= 0x40 and byte <= 0x7e) {
                    self.state = .ground;
                    const params = self.buf[0..self.len];
                    if (byte == 'M' and params.len > 0 and params[0] == '<')
                        return decodeMouse(params[1..]);
                    if (self.len == 0) return key(byte);
                    if (byte != '~') return null;
                    if (std.mem.eql(u8, params, "200")) {
                        self.len = 0;
                        self.state = .paste;
                        return null;
                    }
                    return switch (std.fmt.parseInt(u8, params, 10) catch 0) {
                        1, 7 => .home,
                        4, 8 => .end,
                        5 => .page_up,
                        6 => .page_down,
                        else => null,
                    };
                }
                if (self.len == self.buf.len) {
                    self.state = .discard;
                } else {
                    self.buf[self.len] = byte;
                    self.len += 1;
                }
                return null;
            },
        }
    }
};

fn key(byte: u8) ?Event {
    return switch (byte) {
        'A' => .up,
        'B' => .down,
        'C' => .right,
        'D' => .left,
        'H' => .home,
        'F' => .end,
        else => null,
    };
}

fn decodeMouse(params: []const u8) ?Event {
    var parts = std.mem.splitScalar(u8, params, ';');
    const code = std.fmt.parseInt(u8, parts.next() orelse return null, 10) catch return null;
    const x = std.fmt.parseInt(u16, parts.next() orelse return null, 10) catch return null;
    const y = std.fmt.parseInt(u16, parts.next() orelse return null, 10) catch return null;
    if (x == 0 or y == 0 or parts.next() != null) return null;
    const button: Button = switch (code & ~@as(u8, 28)) {
        0 => .left,
        2 => .right,
        64 => .wheel_up,
        65 => .wheel_down,
        else => return null,
    };
    return .{ .mouse = .{ .x = x, .y = y, .button = button } };
}

test "SGR mouse coordinates are one-based; release and malformed reports don't select" {
    var d = Decoder{};
    const cases = .{
        .{ "\x1b[<0;19;7M", @as(?Event, .{ .mouse = .{ .button = .left, .x = 19, .y = 7 } }) },
        .{ "\x1b[<0;19;7m", @as(?Event, null) },
        .{ "\x1b[<65;2;5M", @as(?Event, .{ .mouse = .{ .button = .wheel_down, .x = 2, .y = 5 } }) },
        .{ "\x1b[<2;0;7M", @as(?Event, null) },
        .{ "\x1b[5~", @as(?Event, .page_up) },
    };
    inline for (cases) |c| {
        for (c[0][0 .. c[0].len - 1]) |byte| try std.testing.expect(d.feed(byte) == null);
        try std.testing.expectEqualDeep(c[1], d.feed(c[0][c[0].len - 1]));
    }
    try std.testing.expect(d.feed(27) == null);
    try std.testing.expectEqualDeep(@as(?Event, .escape), d.timeout());
}

test "bracketed paste never activates an action" {
    var d = Decoder{};
    for ("\x1b[200~q\r\x1b[<0;1;2M\x1b[201~") |byte|
        try std.testing.expect(d.feed(byte) == null);
    try std.testing.expectEqualDeep(@as(?Event, .quit), d.feed('q'));
}
