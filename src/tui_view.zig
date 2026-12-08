const std = @import("std");
const terminal = @import("tui_terminal.zig");
const input = @import("tui_input.zig");
const tree = @import("tree_render.zig");
const Size = terminal.Size;

pub const Action = enum { hide, open, close, return_path };
pub const Edit = enum { hide, open, close };
pub const Command = union(enum) { quit, redraw, pick: usize, launch: usize, edit: struct { index: usize, kind: Edit } };
pub const Labels = struct {
    actions: [4][]const u8,
    no_entries: []const u8,
    rtl: bool = false,
};
const Menu = struct { row: usize, x: usize, y: usize, active: usize = 0 };
const Click = struct { index: usize, x: usize, at: i64 };

pub const View = struct {
    top: usize = 0,
    selected: usize = 0,
    menu: ?Menu = null,
    click: ?Click = null,
    status: ?[]const u8 = null,

    fn capacity(size: Size) usize {
        return size.rows -| 2;
    }

    fn clamp(self: *View, len: usize, size: Size) void {
        self.selected = @min(self.selected, len -| 1);
        self.top = @min(self.top, len -| capacity(size));
    }

    fn reveal(self: *View, len: usize, size: Size) void {
        self.clamp(len, size);
        self.top = @min(self.top, self.selected);
        if (capacity(size) > 0 and self.selected - self.top >= capacity(size))
            self.top = self.selected - capacity(size) + 1;
    }

    pub fn reset(self: *View, len: usize, size: Size) void {
        self.menu = null;
        self.click = null;
        self.reveal(len, size);
    }

    fn activate(row: tree.TuiRow, index: usize) Command {
        return if (row.is_dir) .{ .edit = .{ .index = index, .kind = if (row.closed) .open else .close } } else .{ .pick = index };
    }

    pub fn handle(self: *View, event: input.Event, rows: []const tree.TuiRow, size: Size, now: i64) Command {
        if (event == .quit) return .quit;
        self.clamp(rows.len, size);
        if (event != .mouse) self.click = null;
        if (self.menu) |*menu| {
            const count: usize = if (rows[menu.row].is_dir) 4 else 3;
            switch (event) {
                .escape => self.menu = null,
                .up => menu.active = (menu.active + count - 1) % count,
                .down => menu.active = (menu.active + 1) % count,
                .enter => return self.menuAction(count),
                .mouse => |m| {
                    if (m.button == .left) {
                        const box = menuBox(menu.*, size, count);
                        if (m.x >= box.x and m.x < box.x + box.width and m.y > box.y and m.y <= box.y + count and m.y < size.rows) {
                            menu.active = m.y - box.y - 1;
                            return self.menuAction(count);
                        }
                        self.menu = null;
                    } else if (m.button == .right) {
                        self.menu = null;
                    }
                },
                else => {},
            }
            return .redraw;
        }

        switch (event) {
            .escape => return .quit,
            .up => self.selected -|= 1,
            .down => self.selected +|= 1,
            .page_up => self.selected -|= @max(1, capacity(size)),
            .page_down => self.selected +|= @max(1, capacity(size)),
            .home => self.selected = 0,
            .end => self.selected = rows.len -| 1,
            .enter, .left, .right, .menu => if (rows.len > 0) {
                const row = rows[self.selected];
                switch (event) {
                    .enter => return activate(row, self.selected),
                    .left => if (row.is_dir and !row.closed)
                        return .{ .edit = .{ .index = self.selected, .kind = .close } },
                    .right => if (row.is_dir and row.closed)
                        return .{ .edit = .{ .index = self.selected, .kind = .open } },
                    .menu => if (menuFits(row, size)) {
                        self.reveal(rows.len, size);
                        self.menu = .{ .row = self.selected, .x = 3, .y = self.selected - self.top + 2 };
                    },
                    else => unreachable,
                }
            },
            .mouse => |m| {
                if (m.button == .wheel_up or m.button == .wheel_down) {
                    self.click = null;
                    self.top = if (m.button == .wheel_up) self.top -| 3 else self.top +| 3;
                    self.clamp(rows.len, size);
                    if (capacity(size) > 0 and rows.len > 0)
                        self.selected = std.math.clamp(self.selected, self.top, @min(rows.len - 1, self.top + capacity(size) - 1));
                    return .redraw;
                }
                if (m.y <= 1 or m.y >= size.rows or m.x > size.cols) return .redraw;
                const index = self.top + m.y - 2;
                if (index >= rows.len) return .redraw;
                self.selected = index;
                if (m.button == .right) {
                    self.click = null;
                    if (menuFits(rows[index], size)) self.menu = .{ .row = index, .x = m.x, .y = m.y };
                } else if (self.click) |previous| {
                    const distance = @max(previous.x, m.x) - @min(previous.x, m.x);
                    if (previous.index == index and distance <= 2 and now >= previous.at and now - previous.at <= 400) {
                        self.click = null;
                        return activate(rows[index], index);
                    }
                    self.click = .{ .index = index, .x = m.x, .at = now };
                } else {
                    self.click = .{ .index = index, .x = m.x, .at = now };
                }
            },
            else => {},
        }
        self.reveal(rows.len, size);
        return .redraw;
    }

    fn menuAction(self: *View, count: usize) Command {
        const menu = self.menu.?;
        self.menu = null;
        return switch (actionAt(count, menu.active)) {
            .hide => .{ .edit = .{ .index = menu.row, .kind = .hide } },
            .open => if (count == 4) .{ .edit = .{ .index = menu.row, .kind = .open } } else .{ .launch = menu.row },
            .close => .{ .edit = .{ .index = menu.row, .kind = .close } },
            .return_path => .{ .pick = menu.row },
        };
    }
};

fn actionAt(count: usize, index: usize) Action {
    return @enumFromInt(if (count == 3 and index == 2) 3 else index);
}

const Box = struct { x: usize, y: usize, width: usize };
fn menuFits(row: tree.TuiRow, size: Size) bool {
    return size.cols >= 8 and size.rows >= (if (row.is_dir) @as(usize, 6) else 5);
}

fn menuBox(menu: Menu, size: Size, count: usize) Box {
    const width = @min(33, size.cols);
    return .{ .x = @min(menu.x, size.cols -| width + 1), .y = @min(menu.y, @max(1, size.rows -| (count + 2))), .width = width };
}

const normal = "\x1b[0m";
pub fn paint(writer: *std.Io.Writer, view: View, size: Size, heading: []const u8, lines: []const []const u8, rows: []const tree.TuiRow, labels: Labels, color: bool) !void {
    if (size.cols == 0 or size.rows == 0) return;
    try writer.writeAll(normal ++ "\x1b[H\x1b[2J");
    try writer.writeAll(if (color) "\x1b[1;38;5;117;48;5;236m" else "\x1b[1;7m");
    try fit(writer, " dirtree ", size.cols, false);
    try fit(writer, heading, size.cols -| 9, false);
    try writer.writeAll("\x1b[K" ++ normal);

    const cap = View.capacity(size);
    const scroll = rows.len > cap and cap > 0 and size.cols > 2;
    const thumb_len = if (scroll) @max(1, cap * cap / rows.len) else 0;
    const thumb_start = if (scroll) view.top * (cap - thumb_len) / (rows.len - cap) else 0;
    for (0..cap) |offset| {
        const index = view.top + offset;
        const y = offset + 2;
        try writer.print("\x1b[{d};1H", .{y});
        if (index < lines.len) {
            const selected = index == view.selected;
            if (selected) try writer.writeAll(if (color) "\x1b[1;38;5;231;48;5;24m" else "\x1b[7m");
            try writer.writeAll(if (selected) "▸ " else "  ");
            try fit(writer, lines[index], size.cols -| (if (scroll) @as(usize, 3) else 2), !selected);
            if (selected) try writer.writeAll("\x1b[K" ++ normal);
        } else if (offset == 0 and lines.len == 0) {
            try writer.writeAll("\x1b[2m  ");
            try fit(writer, labels.no_entries, size.cols -| 2, false);
            try writer.writeAll(normal);
        }
        if (scroll) {
            try writer.print("\x1b[{d};{d}H", .{ y, size.cols });
            try writer.writeAll(if (offset >= thumb_start and offset < thumb_start + thumb_len) "┃" else "\x1b[2m│" ++ normal);
        }
    }
    if (size.rows > 1) {
        try writer.print("\x1b[{d};1H", .{size.rows});
        try writer.writeAll(if (color) "\x1b[38;5;252;48;5;236m" else "\x1b[7m");
        if (view.status) |msg| {
            try fit(writer, msg, size.cols, false);
        } else {
            var buf: [128]u8 = undefined;
            const footer = try std.fmt.bufPrint(&buf, " {d}/{d}   ↑↓ · PgUp/PgDn   ↵   m   Esc / q", .{ if (rows.len == 0) 0 else view.selected + 1, rows.len });
            try fit(writer, footer, size.cols, false);
        }
        try writer.writeAll("\x1b[K" ++ normal);
    }
    if (view.menu) |m| {
        const count: usize = if (rows[m.row].is_dir) 4 else 3;
        const box = menuBox(m, size, count);
        if (box.width < 8 or size.rows < count + 2) return;
        try border(writer, box.x, box.y, box.width, "╭", "╮");
        for (0..count) |index| {
            try writer.print("\x1b[{d};{d}H{s}│ ", .{ box.y + index + 1, box.x, if (index == m.active) "\x1b[7m" else if (color) "\x1b[38;5;252;48;5;236m" else normal });
            const label = labels.actions[@intFromEnum(actionAt(count, index))];
            const width = box.width - 3;
            if (labels.rtl) {
                var sink = std.Io.Writer.Discarding.init(&.{});
                const used = try fitCount(&sink.writer, label, width, false);
                for (used..width) |_| try writer.writeByte(' ');
            }
            const used = try fitCount(writer, label, width, false);
            if (!labels.rtl) for (used..width) |_| try writer.writeByte(' ');
            try writer.writeAll("│" ++ normal);
        }
        try border(writer, box.x, box.y + count + 1, box.width, "╰", "╯");
    }
}

fn border(w: *std.Io.Writer, x: usize, y: usize, width: usize, first: []const u8, last: []const u8) !void {
    try w.print("\x1b[{d};{d}H{s}", .{ y, x, first });
    for (0..width - 2) |_| try w.writeAll("─");
    try w.writeAll(last);
}

fn fit(w: *std.Io.Writer, text: []const u8, width: usize, sgr: bool) !void {
    _ = try fitCount(w, text, width, sgr);
}

fn fitCount(w: *std.Io.Writer, text: []const u8, width: usize, sgr: bool) !usize {
    var i: usize = 0;
    var cells: usize = 0;
    while (i < text.len) {
        if (text[i] == 27 and i + 1 < text.len and text[i + 1] == '[') {
            const start = i;
            i += 2;
            while (i < text.len and (std.ascii.isDigit(text[i]) or text[i] == ';')) i += 1;
            if (i < text.len and text[i] == 'm') {
                i += 1;
                if (sgr) try w.writeAll(text[start..i]);
            }
            continue;
        }
        const n = std.unicode.utf8ByteSequenceLength(text[i]) catch 1;
        if (i + n > text.len) break;
        const cp = std.unicode.utf8Decode(text[i..][0..n]) catch 0xfffd;
        const cell = cellWidth(cp);
        if (cell > width -| cells) {
            if (cells < width) {
                try w.writeAll("…");
                cells += 1;
            }
            break;
        }
        if (cp < 32 or (cp >= 127 and cp <= 159)) {
            try w.writeAll("�");
        } else {
            try w.writeAll(text[i..][0..n]);
        }
        cells += cell;
        i += n;
    }
    if (sgr) try w.writeAll(normal);
    return cells;
}

fn cellWidth(cp: u21) usize {
    if ((cp >= 0x300 and cp <= 0x36f) or (cp >= 0xfe00 and cp <= 0xfe0f) or cp == 0x200d) return 0;
    if ((cp >= 0x1100 and cp <= 0x115f) or (cp >= 0x2e80 and cp <= 0xa4cf) or
        (cp >= 0xac00 and cp <= 0xd7a3) or (cp >= 0xf900 and cp <= 0xfaff) or
        (cp >= 0xff01 and cp <= 0xff60) or (cp >= 0x1f300 and cp <= 0x1faff) or
        (cp >= 0x20000 and cp <= 0x3fffd)) return 2;
    return 1;
}

test "double clicks activate only the same row within the threshold" {
    const rows = [_]tree.TuiRow{
        .{ .path = "dir", .is_dir = true, .closed = true, .depth_left = 3 },
        .{ .path = "file", .is_dir = false, .closed = false, .depth_left = 3 },
    };
    const size = Size{ .cols = 80, .rows = 20 };
    const first = input.Event{ .mouse = .{ .x = 6, .y = 2, .button = .left } };
    const second = input.Event{ .mouse = .{ .x = 6, .y = 3, .button = .left } };
    var state = View{};
    try std.testing.expectEqualDeep(@as(Command, .redraw), state.handle(first, &rows, size, 0));
    try std.testing.expectEqualDeep(@as(Command, .redraw), state.handle(second, &rows, size, 10));
    try std.testing.expectEqualDeep(@as(Command, .redraw), state.handle(first, &rows, size, 30));
    try std.testing.expectEqualDeep(@as(Command, .redraw), state.handle(first, &rows, size, 431));
    try std.testing.expectEqualDeep(Command{ .edit = .{ .index = 0, .kind = .open } }, state.handle(first, &rows, size, 440));
    _ = state.handle(second, &rows, size, 441);
    try std.testing.expectEqualDeep(Command{ .pick = 1 }, state.handle(second, &rows, size, 445));
}

test "small terminals never activate an invisible context menu" {
    const rows = [_]tree.TuiRow{.{ .path = "dir", .is_dir = true, .closed = true, .depth_left = 1 }};
    const small = Size{ .cols = 12, .rows = 4 };
    var view = View{};
    _ = view.handle(.menu, &rows, small, 0);
    try std.testing.expect(view.menu == null);
    _ = view.handle(.{ .mouse = .{ .button = .right, .x = 3, .y = 2 } }, &rows, small, 0);
    try std.testing.expect(view.menu == null);
}

test "screen clamps a menu at the right and bottom edges and keeps wide text whole" {
    const box = menuBox(.{ .row = 0, .x = 80, .y = 20 }, .{ .cols = 80, .rows = 20 }, 4);
    try std.testing.expectEqual(@as(usize, 48), box.x);
    try std.testing.expectEqual(@as(usize, 14), box.y);
    var buf: [32]u8 = undefined;
    var w = std.Io.Writer.fixed(&buf);
    try std.testing.expectEqual(@as(usize, 3), try fitCount(&w, "日本", 3, false));
    try std.testing.expectEqualStrings("日…", w.buffered());
}
