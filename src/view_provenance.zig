const std = @import("std");
const i18n = @import("i18n/mod.zig");

pub const ScalarSources = struct {
	default_state: ?[]const u8 = null,
	depth: ?[]const u8 = null,
	sort_mode: ?[]const u8 = null,
	sort_direction: ?[]const u8 = null,
	color_preference: ?[]const u8 = null,
	hyperlink_preference: ?[]const u8 = null,
	max_lines: ?[]const u8 = null,
	note_column: ?[]const u8 = null,
};

pub const Setting = struct {
	source: []const u8,
	key: []const u8,
	value: []const u8,
};

/// Collect distinct applied path rules across a traversal. Entries borrow the
/// effective state's strings and remain valid until it is freed.
pub const AppliedRules = struct {
	allocator: std.mem.Allocator,
	items: std.ArrayList(Setting) = .empty,

	pub fn deinit(self: *AppliedRules) void {
		self.items.deinit(self.allocator);
	}

	pub fn remember(self: *AppliedRules, setting: ?Setting) !void {
		const item = setting orelse return;
		for (self.items.items) |old| {
			if (std.mem.eql(u8, item.source, old.source) and std.mem.eql(u8, item.key, old.key) and std.mem.eql(u8, item.value, old.value)) return;
		}
		try self.items.append(self.allocator, item);
	}
};

pub fn writeSetting(writer: anytype, source: []const u8, key: []const u8, value: anytype) !void {
	const separator: []const u8 = if (source.len > 0 and std.fs.path.isSep(source[source.len - 1])) "" else &.{std.fs.path.sep};
	try writer.print("{s} {s}{s}.dirtree-state: {s}=", .{ i18n.tr().inherited_from, source, separator, key });
	if (@TypeOf(value) == []const u8)
		try writer.print("{s}\n", .{value})
	else
		try writer.print("{}\n", .{value});
}

pub fn writeAdvice(writer: anytype, suggest_depth: bool) !void {
	try writer.print("{s} .dirtree-state.\n", .{i18n.tr().inherited_override});
	if (suggest_depth) try writer.writeAll("  dirtree depth N\n");
}
