const std = @import("std");
const builtin = @import("builtin");
const terminal = @import("tui_terminal.zig");
const input = @import("tui_input.zig");
const screen = @import("tui_view.zig");
const tree = @import("tree_render.zig");
const path_eval = @import("path_eval.zig");
const scm = @import("scm.zig");
const runtime = @import("runtime.zig");
const state = @import("state.zig");
const words = @import("tui_words.zig");

pub const usage = "dirtree tui";
pub const Edit = screen.Edit;
pub const Save = *const fn (std.mem.Allocator, []const u8, Edit, []const u8) anyerror!void;

const Snapshot = struct {
    arena: std.heap.ArenaAllocator,
    heading: []const u8,
    rows: []const tree.TuiRow,
    lines: []const []const u8,
    color: bool,

    fn load(backing: std.mem.Allocator, root: []const u8, configuration: anytype) !Snapshot {
        var arena = std.heap.ArenaAllocator.init(backing);
        errdefer arena.deinit();
        const a = arena.allocator();
        var effective = try path_eval.buildEffectiveState(a, root);
        defer effective.deinit();
        if (effective.invalid_regex != null) return error.InvalidTreeRules;
        var priority = scm.collectPriorityPaths(a, root) catch scm.PriorityPaths{ .allocator = a };
        defer priority.deinit();
        var cfg = configuration.*;
        cfg.stdout_is_tty = true;
        var rc = tree.resolveRenderConfig(&cfg, &effective);
        rc.use_hyperlinks = false;
        rc.use_color = rc.use_color and runtime.getEnv("NO_COLOR") == null;
        rc.report_hidden = false;
        rc.tui_safe_text = true;
        var rows = tree.TuiRows{ .allocator = a };
        rc.tui_rows = &rows;
        var output = std.Io.Writer.Allocating.init(a);
        var unused = std.Io.Writer.Discarding.init(&.{});
        try tree.renderTree(a, &output.writer, &unused.writer, root, &effective, if (priority.enabled) &priority.dirs else null, if (priority.enabled) &priority.files else null, rc);
        var tokens = std.mem.splitScalar(u8, output.written(), '\n');
        const heading = tokens.next() orelse "";
        const lines = try a.alloc([]const u8, rows.items.items.len);
        for (lines) |*line| line.* = tokens.next() orelse return error.InvalidTreeRows;
        return .{ .arena = arena, .heading = heading, .rows = rows.items.items, .lines = lines, .color = rc.use_color };
    }
};

/// The state format treats wildcard tokens and comments as syntax. Verify the
/// exact rule survives the actual state parser before touching a user's file.
pub fn checkLiteral(a: std.mem.Allocator, path: []const u8) !void {
    if (std.mem.indexOfAny(u8, path, "\r\n") != null) return error.UnrepresentablePath;
    const sample = try std.fmt.allocPrint(a, "ver=1.2\nhide=[\n\t{s}\n]\n", .{path});
    defer a.free(sample);
    var parsed = try state.parseStateFile(a, sample);
    defer parsed.deinit();
    if (parsed.hide_entries.items.len != 1 or !state.StateFile.hasLiteral(parsed.hide_entries.items, path))
        return error.UnrepresentablePath;
}

pub fn run(backing: std.mem.Allocator, io: std.Io, root: []const u8, configuration: anytype, save: Save) !?[]const u8 {
    if (comptime !terminal.supported) return error.UnsupportedTerminal;
    if (std.mem.eql(u8, runtime.getEnv("TERM") orelse "", "dumb")) return error.NotATerminal;
    var term = try terminal.Terminal.open(io);
    defer term.close();
    var snap = try Snapshot.load(backing, root, configuration);
    defer snap.arena.deinit();
    var frame = std.Io.Writer.Allocating.init(backing);
    defer frame.deinit();
    var view = screen.View{};
    var decoder = input.Decoder{};
    var size = term.size();
    var dirty = true;
    var status: [768]u8 = undefined;
    var openers: std.ArrayList(std.c.pid_t) = .empty;
    defer openers.deinit(backing);
    while (true) {
        if (comptime builtin.os.tag != .windows) {
            if (reapOpeners(&openers)) {
                view.status = words.errorText(&status, .open_error, error.OpenerFailed);
                dirty = true;
            }
        }
        if (dirty) {
            frame.clearRetainingCapacity();
            try frame.writer.writeAll("\x1b[?2026h");
            try screen.paint(&frame.writer, view, size, snap.heading, snap.lines, snap.rows, words.current().labels(), snap.color);
            try frame.writer.writeAll("\x1b[?2026l");
            try term.write(frame.written());
            dirty = false;
        }
        const packet = try term.read();
        const event = switch (packet) {
            .byte => |byte| decoder.feed(byte),
            .event => |ev| ev,
            .tick => blk: {
                const next = term.size();
                if (next.cols != size.cols or next.rows != size.rows) {
                    size = next;
                    view.reset(snap.rows.len, size);
                    dirty = true;
                }
                break :blk decoder.timeout();
            },
            .disconnected => return null,
        } orelse continue;
        if (event == .mouse) {
            const next = term.size();
            if (next.cols != size.cols or next.rows != size.rows) {
                size = next;
                view.reset(snap.rows.len, size);
                dirty = true;
                continue; // The click used coordinates from an obsolete frame.
            }
        }
        const command = view.handle(event, snap.rows, size, std.Io.Clock.awake.now(io).toMilliseconds());
        view.status = null;
        switch (command) {
            .quit => return null,
            .redraw => {},
            .pick => |idx| return try std.fs.path.join(backing, &.{ root, snap.rows[idx].path }),
            .launch => |idx| {
                const absolute = try std.fs.path.join(backing, &.{ root, snap.rows[idx].path });
                defer backing.free(absolute);
                launchFile(io, absolute, backing, &openers) catch |err| {
                    view.status = words.errorText(&status, .open_error, err);
                };
            },
            .edit => |edit| {
                const path = snap.rows[edit.index].path;
                save(backing, root, edit.kind, path) catch |err| {
                    view.status = words.errorText(&status, .save_error, err);
                    dirty = true;
                    continue;
                };
                const replacement = Snapshot.load(backing, root, configuration) catch |err| {
                    view.status = words.errorText(&status, .save_error, err);
                    dirty = true;
                    continue;
                };
                if (edit.kind != .hide) {
                    for (replacement.rows, 0..) |row, idx| {
                        if (std.mem.eql(u8, row.path, path)) {
                            view.selected = idx;
                            break;
                        }
                    }
                }
                snap.arena.deinit();
                snap = replacement;
                view.reset(snap.rows.len, size);
            },
        }
        dirty = true;
    }
}

fn launchFile(io: std.Io, absolute: []const u8, a: std.mem.Allocator, openers: *std.ArrayList(std.c.pid_t)) !void {
    if (comptime builtin.os.tag == .windows) return @import("tui_windows.zig").openFile(absolute);
    const command = if (builtin.os.tag == .macos) "open" else "xdg-open";
    try openers.ensureUnusedCapacity(a, 1);
    const child = try std.process.spawn(io, .{
        .argv = &.{ command, absolute },
        .stdin = .ignore,
        .stdout = .ignore,
        .stderr = .ignore,
    });
    // No pipes or other resources are retained. Poll only the children this
    // session launched; an app that stays in the foreground cannot block UI.
    openers.appendAssumeCapacity(child.id.?);
}

fn reapOpeners(openers: *std.ArrayList(std.c.pid_t)) bool {
    var failed = false;
    var i: usize = 0;
    while (i < openers.items.len) {
        var status: c_int = 0;
        const result = std.c.waitpid(openers.items[i], &status, std.posix.W.NOHANG);
        if (result == 0 or (result < 0 and std.posix.errno(result) == .INTR)) {
            i += 1;
        } else {
            _ = openers.swapRemove(i);
            if (result < 0 or status != 0) failed = true;
        }
    }
    return failed;
}

test "unrepresentable paths are refused before saving" {
    try checkLiteral(std.testing.allocator, "directory/a file");
    for ([_][]const u8{ "#comment", "a*b", " leading", "trailing ", "line\nclose=[", "]", "!name" }) |path|
        try std.testing.expectError(error.UnrepresentablePath, checkLiteral(std.testing.allocator, path));
}
