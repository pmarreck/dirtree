const std = @import("std");
const os = @import("builtin").os.tag;
const File = std.Io.File;
const posix = std.posix;

pub const Size = struct { cols: usize, rows: usize };
pub const supported = os == .linux or os == .macos or os == .windows;
pub const Read = union(enum) { byte: u8, event: @import("tui_input.zig").Event, tick, disconnected };
pub const enter_screen = "\x1b[?1049h\x1b[?25l\x1b[?7l\x1b[?1000h\x1b[?1006h\x1b[?2004h";
pub const leave_screen = "\x1b[?2026l\x1b[0m\x1b[?2004l\x1b[?1006l\x1b[?1000l\x1b[?7h\x1b[?25h\x1b[?1049l";

// Darwin's controlling-terminal alias is selectable, but poll reports it as
// invalid. Use the Darwin fd_set ABI only on that platform.
const DarwinFdSet = extern struct { bits: [32]u32 = @splat(0) };
extern "c" fn select(c_int, *DarwinFdSet, ?*DarwinFdSet, ?*DarwinFdSet, *posix.timeval) c_int;

fn ready(fd: File.Handle) !enum { input, tick, disconnected } {
    if (comptime os == .macos) {
        var set = DarwinFdSet{};
        if (fd < 0 or fd >= set.bits.len * 32) return error.TerminalDescriptorOutOfRange;
        const index: usize = @intCast(fd);
        set.bits[index / 32] |= @as(u32, 1) << @intCast(index % 32);
        var timeout: posix.timeval = .{ .sec = 0, .usec = 45000 };
        const result = select(fd + 1, &set, null, null, &timeout);
        return switch (posix.errno(result)) {
            .SUCCESS => if (result == 0) .tick else .input,
            .INTR => .tick,
            else => |err| posix.unexpectedErrno(err),
        };
    }
    var fds = [_]posix.pollfd{.{ .fd = fd, .events = posix.POLL.IN, .revents = 0 }};
    if (try posix.poll(&fds, 45) == 0) return .tick;
    return if (fds[0].revents & posix.POLL.IN != 0) .input else .disconnected;
}

pub const Terminal = if (os == .windows) @import("tui_windows.zig").Terminal else if (supported) struct {
    file: File,
    io: std.Io,
    original: posix.termios,
    old_term: posix.Sigaction,
    old_hup: posix.Sigaction,
    old_int: posix.Sigaction,
    pending: [256]u8 = undefined,
    start: usize = 0,
    end: usize = 0,

    var interrupted: std.atomic.Value(bool) = .init(false);

    fn signal(_: posix.SIG) callconv(.c) void {
        interrupted.store(true, .monotonic);
    }

    pub fn open(io: std.Io) !@This() {
        const file = try std.Io.Dir.cwd().openFile(io, "/dev/tty", .{ .mode = .read_write });
        errdefer file.close(io);
        const original = try posix.tcgetattr(file.handle);
        var raw = original;
        raw.lflag.ICANON = false;
        raw.lflag.ECHO = false;
        raw.lflag.ISIG = false;
        raw.iflag.IXON = false;
        raw.iflag.ICRNL = false;
        raw.cc[@intFromEnum(posix.V.MIN)] = 1;
        raw.cc[@intFromEnum(posix.V.TIME)] = 0;
        var old_term: posix.Sigaction = undefined;
        var old_hup: posix.Sigaction = undefined;
        var old_int: posix.Sigaction = undefined;
        const act = posix.Sigaction{ .handler = .{ .handler = signal }, .mask = posix.sigemptyset(), .flags = 0 };
        interrupted.store(false, .monotonic);
        posix.sigaction(.TERM, &act, &old_term);
        posix.sigaction(.HUP, &act, &old_hup);
        posix.sigaction(.INT, &act, &old_int);
        errdefer {
            posix.sigaction(.INT, &old_int, null);
            posix.sigaction(.HUP, &old_hup, null);
            posix.sigaction(.TERM, &old_term, null);
        }
        try posix.tcsetattr(file.handle, .FLUSH, raw);
        errdefer posix.tcsetattr(file.handle, .FLUSH, original) catch {};
        errdefer file.writeStreamingAll(io, leave_screen) catch {};
        try file.writeStreamingAll(io, enter_screen);
        return .{ .file = file, .io = io, .original = original, .old_term = old_term, .old_hup = old_hup, .old_int = old_int };
    }

    pub fn close(self: *@This()) void {
        self.file.writeStreamingAll(self.io, leave_screen) catch {};
        posix.tcsetattr(self.file.handle, .FLUSH, self.original) catch {};
        posix.sigaction(.INT, &self.old_int, null);
        posix.sigaction(.HUP, &self.old_hup, null);
        posix.sigaction(.TERM, &self.old_term, null);
        self.file.close(self.io);
    }

    pub fn size(self: *const @This()) Size {
        var ws: posix.winsize = .{ .row = 0, .col = 0, .xpixel = 0, .ypixel = 0 };
        if (std.c.ioctl(self.file.handle, @bitCast(@as(u32, posix.T.IOCGWINSZ)), &ws) != 0)
            return .{ .cols = 80, .rows = 24 };
        return .{ .cols = if (ws.col > 0) ws.col else 80, .rows = if (ws.row > 0) ws.row else 24 };
    }

    pub fn read(self: *@This()) !Read {
        if (interrupted.load(.monotonic)) return .disconnected;
        if (self.start == self.end) {
            switch (try ready(self.file.handle)) {
                .input => {},
                .tick => return .tick,
                .disconnected => return .disconnected,
            }
            self.end = self.file.readStreaming(self.io, &.{&self.pending}) catch |err| switch (err) {
                error.EndOfStream => return .disconnected,
                else => return err,
            };
            self.start = 0;
            if (self.end == 0) return .disconnected;
        }
        defer self.start += 1;
        return .{ .byte = self.pending[self.start] };
    }

    pub fn write(self: *@This(), bytes: []const u8) !void {
        try self.file.writeStreamingAll(self.io, bytes);
    }
} else struct {};
