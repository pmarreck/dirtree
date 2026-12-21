const std = @import("std");
const runtime = @import("runtime.zig");

pub const EntryKind = enum {
	directory,
	file,
	symlink,
};

pub const DirEntry = struct {
	name: []const u8, // owned by caller/arena
	kind: EntryKind,
	mtime: i128, // nanoseconds since epoch
	mode: u32, // permission bits from stat
};

pub const StatInfo = struct {
	mtime: i128,
	mode: u32,
};

pub const SortMode = enum {
	modified,
	alpha,
};

pub const SortDirection = enum {
	asc,
	desc,
};

/// Scan a directory and return sorted entries.
/// Caller owns the returned slice and all name strings (allocated from `allocator`).
pub fn scanDir(
	allocator: std.mem.Allocator,
	dir_path: []const u8,
	sort_mode: SortMode,
	sort_direction: SortDirection,
) ![]DirEntry {
	if (@import("builtin").os.tag == .wasi) return fixture(allocator, dir_path, sort_direction);
	var entries: std.ArrayListUnmanaged(DirEntry) = .empty;
	defer entries.deinit(allocator);

	const io = runtime.io();
	var dir = std.Io.Dir.cwd().openDir(io, dir_path, .{ .iterate = true }) catch |err| {
		switch (err) {
			error.AccessDenied, error.FileNotFound => return try entries.toOwnedSlice(allocator),
			else => return err,
		}
	};
	defer dir.close(io);

	const need_stat = sort_mode == .modified;
	var iter = dir.iterate();
	while (try iter.next(io)) |entry| {
		const kind: EntryKind = switch (entry.kind) {
			.directory => .directory,
			.sym_link => .symlink,
			else => .file,
		};

		// Only stat when needed for mtime sorting; mode is fetched lazily during render
		const stat_info: StatInfo = if (need_stat) getStatInfo(dir, entry.name) else .{ .mtime = 0, .mode = 0 };

		const name = try allocator.dupe(u8, entry.name);
		try entries.append(allocator, .{
			.name = name,
			.kind = kind,
			.mtime = stat_info.mtime,
			.mode = stat_info.mode,
		});
	}

	const items = try entries.toOwnedSlice(allocator);

	// Sort
	switch (sort_mode) {
		.modified => {
			switch (sort_direction) {
				.desc => std.mem.sort(DirEntry, items, {}, modifiedDescCmp),
				.asc => std.mem.sort(DirEntry, items, {}, modifiedAscCmp),
			}
		},
		.alpha => {
			switch (sort_direction) {
				.asc => std.mem.sort(DirEntry, items, {}, alphaAscCmp),
				.desc => std.mem.sort(DirEntry, items, {}, alphaDescCmp),
			}
		},
	}

	return items;
}

/// Check if a directory has any children (non-empty).
pub fn dirHasChildren(dir_path: []const u8) bool {
	if (@import("builtin").os.tag == .wasi) return true; // Sample directories are inferred from their children.
	const io = runtime.io();
	var dir = std.Io.Dir.cwd().openDir(io, dir_path, .{ .iterate = true }) catch return false;
	defer dir.close(io);
	var iter = dir.iterate();
	if ((iter.next(io) catch null)) |_| {
		return true;
	}
	return false;
}

// Supplied only by the browser reactor; every entry is an in-memory file.
pub var sample: []const []const u8 = &.{};

// @big_o {"function":"dir_scan.exists","id":"fixture_lookup","n":"sample file count","m":"path bytes","work":"path comparisons","model":"O(n*m)"}
pub fn exists(path: []const u8) bool {
    if (std.mem.eql(u8,path,".")) return true;
    for (sample) |file| {
        if (std.mem.startsWith(u8, file, path) and (file.len == path.len or file[path.len] == '/')) return true;
    }
    return false;
}

// @big_o {"function":"dir_scan.fixture","id":"fixture_scan","n":"sample files","m":"maximum path bytes","work":"prefix comparisons and sorting","model":"O(n*m*log(n+1))"}
fn fixture(a: std.mem.Allocator, path: []const u8, direction: SortDirection) ![]DirEntry {
    var entries: std.ArrayList(DirEntry) = .empty;
    var seen: std.StringHashMapUnmanaged(void) = .empty;
    const prefix = if (path.len == "~/orbit".len) "" else path["~/orbit/".len..];
    for (sample) |file| {
        if (prefix.len > 0 and (!std.mem.startsWith(u8,file,prefix) or file.len <= prefix.len or file[prefix.len] != '/')) continue;
        const child = if (prefix.len == 0) file else file[prefix.len+1..];
        const end = std.mem.indexOfScalar(u8,child,'/') orelse child.len;
        const name = child[0..end];
        if ((try seen.getOrPut(a,name)).found_existing) continue;
        try entries.append(a,.{.name=try a.dupe(u8,name),.kind=if (end == child.len) .file else .directory,.mode=0,.mtime=0});
    }
    if (direction == .asc) std.mem.sort(DirEntry,entries.items,{},alphaAscCmp) else std.mem.sort(DirEntry,entries.items,{},alphaDescCmp);
    return entries.toOwnedSlice(a);
}

fn getStatInfo(dir: std.Io.Dir, name: []const u8) StatInfo {
	const stat = dir.statFile(runtime.io(), name, .{}) catch |err| {
		switch (err) {
			else => return .{ .mtime = 0, .mode = 0 },
		}
	};
	return .{
		.mtime = @intCast(stat.mtime.nanoseconds),
		.mode = if (std.Io.File.Permissions.has_executable_bit) @intCast(stat.permissions.toMode()) else 0,
	};
}

// Sort comparisons

fn modifiedDescCmp(_: void, a: DirEntry, b: DirEntry) bool {
	if (a.mtime != b.mtime) return a.mtime > b.mtime;
	return std.mem.lessThan(u8, a.name, b.name);
}

fn modifiedAscCmp(_: void, a: DirEntry, b: DirEntry) bool {
	if (a.mtime != b.mtime) return a.mtime < b.mtime;
	return std.mem.lessThan(u8, a.name, b.name);
}

fn alphaAscCmp(_: void, a: DirEntry, b: DirEntry) bool {
	return std.mem.lessThan(u8, a.name, b.name);
}

fn alphaDescCmp(_: void, a: DirEntry, b: DirEntry) bool {
	return std.mem.lessThan(u8, b.name, a.name);
}

/// Free entries returned by scanDir.
pub fn freeEntries(allocator: std.mem.Allocator, entries: []DirEntry) void {
	for (entries) |e| {
		allocator.free(e.name);
	}
	allocator.free(entries);
}

// Tests

test "scanDir returns entries for current directory" {
	const allocator = std.testing.allocator;
	const entries = try scanDir(allocator, ".", .alpha, .asc);
	defer freeEntries(allocator, entries);
	// The project root must actually contain build.zig — assert it by name, not
	// just len>0 (which a broken scanner returning garbage could also satisfy).
	var found_build_zig = false;
	for (entries) |e| {
		if (std.mem.eql(u8, e.name, "build.zig")) found_build_zig = true;
	}
	try std.testing.expect(found_build_zig);
}

test "scanDir alpha sort is alphabetical" {
	const allocator = std.testing.allocator;
	const entries = try scanDir(allocator, ".", .alpha, .asc);
	defer freeEntries(allocator, entries);
	// Verify sorted
	for (1..entries.len) |i| {
		try std.testing.expect(!std.mem.lessThan(u8, entries[i].name, entries[i - 1].name));
	}
}

test "scanDir nonexistent dir returns empty" {
	const allocator = std.testing.allocator;
	const entries = try scanDir(allocator, "/nonexistent_dir_xyz", .alpha, .asc);
	defer freeEntries(allocator, entries);
	try std.testing.expectEqual(@as(usize, 0), entries.len);
}
