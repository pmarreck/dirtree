const std = @import("std");
const win = std.os.windows;
const terminal = @import("tui_terminal.zig");
const input = @import("tui_input.zig");
const Handle = win.HANDLE;
const Coord = extern struct { x: i16, y: i16 };
const Rect = extern struct { left: i16, top: i16, right: i16, bottom: i16 };
const Info = extern struct { size: Coord, cursor: Coord, attributes: u16, window: Rect, max_size: Coord };
const Key = extern struct { down: i32, repeat: u16, code: u16, scan: u16, char: u16, modifiers: u32 };
const Mouse = extern struct { position: Coord, buttons: u32, modifiers: u32, flags: u32 };
const Record = extern struct { kind: u16, event: extern union { key: Key, mouse: Mouse } };

extern "kernel32" fn CreateFileW([*:0]const u16, u32, u32, ?*anyopaque, u32, u32, ?Handle) callconv(.winapi) Handle;
extern "kernel32" fn GetConsoleMode(Handle, *u32) callconv(.winapi) i32;
extern "kernel32" fn SetConsoleMode(Handle, u32) callconv(.winapi) i32;
extern "kernel32" fn GetConsoleScreenBufferInfo(Handle, *Info) callconv(.winapi) i32;
extern "kernel32" fn WaitForSingleObject(Handle, u32) callconv(.winapi) u32;
extern "kernel32" fn ReadConsoleInputW(Handle, *Record, u32, *u32) callconv(.winapi) i32;
extern "kernel32" fn WriteConsoleW(Handle, [*]const u16, u32, *u32, ?*anyopaque) callconv(.winapi) i32;

pub const Terminal = struct {
    in: Handle,
    out: Handle,
    in_mode: u32,
    out_mode: u32,
    pressed: u32 = 0,

    fn console(name: [*:0]const u16) !Handle {
        const handle = CreateFileW(name, 0xc0000000, 3, null, 3, 0, null);
        if (@intFromPtr(handle) == std.math.maxInt(usize)) return error.NotATerminal;
        return handle;
    }

    pub fn open(_: std.Io) !Terminal {
        const in = try console(std.unicode.utf8ToUtf16LeStringLiteral("CONIN$"));
        errdefer win.CloseHandle(in);
        const out = try console(std.unicode.utf8ToUtf16LeStringLiteral("CONOUT$"));
        errdefer win.CloseHandle(out);
        var in_mode: u32 = 0;
        var out_mode: u32 = 0;
        if (GetConsoleMode(in, &in_mode) == 0 or GetConsoleMode(out, &out_mode) == 0) return error.NotATerminal;
        // Window + mouse events and explicit Quick Edit control; no cooked input.
        if (SetConsoleMode(in, 0x98) == 0) return error.NotATerminal;
        errdefer _ = SetConsoleMode(in, in_mode);
        if (SetConsoleMode(out, out_mode | 0x07) == 0) return error.NotATerminal;
        errdefer _ = SetConsoleMode(out, out_mode);
        var self = Terminal{ .in = in, .out = out, .in_mode = in_mode, .out_mode = out_mode };
        errdefer self.write(terminal.leave_screen) catch {};
        try self.write(terminal.enter_screen);
        return self;
    }

    pub fn close(self: *Terminal) void {
        self.write(terminal.leave_screen) catch {};
        _ = SetConsoleMode(self.in, self.in_mode);
        _ = SetConsoleMode(self.out, self.out_mode);
        win.CloseHandle(self.out);
        win.CloseHandle(self.in);
    }

    pub fn size(self: *const Terminal) terminal.Size {
        var info: Info = undefined;
        if (GetConsoleScreenBufferInfo(self.out, &info) == 0) return .{ .cols = 80, .rows = 24 };
        return .{
            .cols = @intCast(@max(1, @as(i32, info.window.right) - info.window.left + 1)),
            .rows = @intCast(@max(1, @as(i32, info.window.bottom) - info.window.top + 1)),
        };
    }

    pub fn read(self: *Terminal) !terminal.Read {
        switch (WaitForSingleObject(self.in, 45)) {
            0 => {},
            258 => return .tick,
            else => return .disconnected,
        }
        var record: Record = undefined;
        var count: u32 = 0;
        if (ReadConsoleInputW(self.in, &record, 1, &count) == 0 or count == 0) return .disconnected;
        const event: input.Event = switch (record.kind) {
            1 => blk: {
                const k = record.event.key;
                if (k.down == 0) return .tick;
                break :blk switch (k.code) {
                    0x1b => .escape,
                    0x0d => .enter,
                    0x21 => .page_up,
                    0x22 => .page_down,
                    0x23 => .end,
                    0x24 => .home,
                    0x25 => .left,
                    0x26 => .up,
                    0x27 => .right,
                    0x28 => .down,
                    0x5d => .menu,
                    else => switch (k.char) {
                        'q', 3 => .quit,
                        'm' => .menu,
                        else => return .tick,
                    },
                };
            },
            2 => blk: {
                const m = record.event.mouse;
                const changed = m.buttons & ~self.pressed;
                self.pressed = m.buttons & 0xffff;
                if (m.position.x < 0 or m.position.y < 0) return .tick;
                const button: input.Button = switch (m.flags) {
                    4 => if (m.buttons & 0x80000000 != 0) .wheel_down else .wheel_up,
                    0 => if (changed & 1 != 0) .left else if (changed & 2 != 0) .right else return .tick,
                    2 => if (m.buttons & 1 != 0) .left else return .tick,
                    else => return .tick,
                };
                var info: Info = undefined;
                if (GetConsoleScreenBufferInfo(self.out, &info) == 0) return .tick;
                const x = @as(i32, m.position.x) - info.window.left;
                const y = @as(i32, m.position.y) - info.window.top;
                if (x < 0 or y < 0) return .tick;
                break :blk .{ .mouse = .{ .button = button, .x = @as(usize, @intCast(x)) + 1, .y = @as(usize, @intCast(y)) + 1 } };
            },
            else => return .tick,
        };
        return .{ .event = event };
    }

    pub fn write(self: *Terminal, bytes: []const u8) !void {
        const utf16 = try std.unicode.utf8ToUtf16LeAlloc(std.heap.page_allocator, bytes);
        defer std.heap.page_allocator.free(utf16);
        var rest: []const u16 = utf16;
        while (rest.len > 0) {
            var written: u32 = 0;
            if (WriteConsoleW(self.out, rest.ptr, @intCast(@min(rest.len, 16384)), &written, null) == 0 or written == 0)
                return error.WriteFailed;
            rest = rest[written..];
        }
    }
};

extern "shell32" fn ShellExecuteW(?win.HWND, ?[*:0]const u16, [*:0]const u16, ?[*:0]const u16, ?[*:0]const u16, i32) callconv(.winapi) usize;

pub fn openFile(path: []const u8) !void {
    const a = std.heap.page_allocator;
    const path_w = try std.unicode.utf8ToUtf16LeAllocZ(a, path);
    defer a.free(path_w);
    if (ShellExecuteW(null, std.unicode.utf8ToUtf16LeStringLiteral("open"), path_w.ptr, null, null, 1) <= 32)
        return error.OpenerFailed;
}
