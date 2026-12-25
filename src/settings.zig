//! Per-directory PB JSON. Keep legacy input read-only unless explicitly
//! running in compatibility mode. No fallback from a broken current file.
const std = @import("std");
const state = @import("state.zig");
const runtime = @import("runtime.zig");
const Allocator = std.mem.Allocator;
pub const current = ".dirtree-state.pb.json";
pub const legacy = ".dirtree-state";
pub const backup = current ++ ".v1.bak";
pub const hidden_files = .{
    .{ legacy, "^\\.dirtree-state$" },
    .{ current, "^\\.dirtree-state\\.pb\\.json$" },
    .{ backup, "^\\.dirtree-state\\.pb\\.json\\.v1\\.bak$" },
};

pub fn isStateFile(name: []const u8) bool {
    inline for (hidden_files) |entry| {
        if (std.mem.eql(u8, name, entry[0])) return true;
    }
    return false;
}

const limit = 16 * 1024 * 1024;

// Text-only settings profile: pb_json 1feee596679d392868621440c913d2e101ef5910
// FORMAT.md, PrintableBinary map 2a876f2300b9dfe9e08f478835b62c9db3db738f.
// Paths and notes are always literal text, never tagged binary payloads.
const marker = "\u{f000}";
const alphabet = "·¯«»ϟ¿¡ª⌫⇥¶↧§⏎ȯʘƔ¹²º³µɨ⏹©¦Ƶ⎋Ξǁǀ¬ˮ⧷";
const symbols = std.StaticStringMap(u8).initComptime(blk: {
    var pairs: [34]struct { []const u8, u8 } = undefined;
    var it = std.unicode.Utf8View.initComptime(alphabet).iterator();
    for (&pairs, 0..) |*pair, i| {
        pair.* = .{ it.nextCodepointSlice().?, switch (i) {
            32 => '"',
            33 => '\\',
            else => @intCast(i),
        } };
    }
    if (it.nextCodepointSlice() != null) @compileError("PB alphabet mismatch");
    break :blk pairs;
});

// @big_o {"function":"settings.text","id":"pb_text","n":"UTF-8 bytes","work":"scalar visits","model":"O(n)"}
fn text(a: Allocator, input: []const u8, comptime encoding: bool) ![]const u8 {
    const view = try std.unicode.Utf8View.init(input);
    var it = view.iterator();
    var out: std.ArrayList(u8) = .empty;
    while (it.nextCodepointSlice()) |unit| {
        const quote = std.mem.eql(u8, unit, marker);
        const byte = symbols.get(unit);
        if (unit[0] < 32 or unit[0] == '"' or unit[0] == '\\') {
            if (!encoding) return error.InvalidPbText;
            const i: usize = switch (unit[0]) {
                '"' => 32,
                '\\' => 33,
                else => unit[0],
            };
            var glyphs = std.unicode.Utf8View.initComptime(alphabet).iterator();
            for (0..i) |_| _ = glyphs.nextCodepointSlice();
            try out.appendSlice(a, glyphs.nextCodepointSlice().?);
        } else if (encoding) {
            if (quote or byte != null) try out.appendSlice(a, marker);
            try out.appendSlice(a, unit);
        } else if (quote) {
            const next = it.nextCodepointSlice() orelse return error.InvalidPbQuote;
            if (!symbols.has(next) and !std.mem.eql(u8, next, marker)) return error.InvalidPbQuote;
            try out.appendSlice(a, next);
        } else if (byte) |b| {
            try out.append(a, b);
        } else try out.appendSlice(a, unit);
    }
    return out.items;
}

// Only this dictionary uses PB path identifiers as keys. Generic PB JSON
// tools leave keys alone; dirtree applies text() to these paths exactly once.
const Notes = struct {
    version: u8 = 1,
    entries: []const state.AnnotateEntry = &.{},

    // @big_o {"function":"settings.Notes.jsonParse","id":"parse_notes","n":"annotation bytes","work":"JSON parsing and key probes","model":"O(n)","basis":"expected"}
    pub fn jsonParse(a: Allocator, source: anytype, options: std.json.ParseOptions) !Notes {
        if (try source.peekNextTokenType() == .array_begin) {
            return .{ .entries = try std.json.innerParse([]const state.AnnotateEntry, a, source, options) };
        }
        const notes = try std.json.innerParse(std.json.ArrayHashMap(std.json.Value), a, source, options);
        const entries = try a.alloc(state.AnnotateEntry, notes.map.count());
        for (entries, notes.map.keys(), notes.map.values()) |*entry, path, value| {
            if (value != .string) return error.UnexpectedToken;
            entry.* = .{ .path = path, .description = value.string };
        }
        return .{ .version = 2, .entries = entries };
    }

    // @big_o {"function":"settings.Notes.jsonStringify","id":"write_notes","n":"encoded bytes","work":"bytes emitted","model":"O(n)"}
    pub fn jsonStringify(self: Notes, writer: anytype) !void {
        if (self.version == 1) return writer.write(self.entries);
        try writer.beginObject();
        for (self.entries) |entry| {
            try writer.objectField(entry.path);
            try writer.write(entry.description);
        }
        try writer.endObject();
    }
};

const Document = struct {
    version: u8,
    default: ?state.DefaultState = null,
    depth: ?u32 = null,
    sort: ?state.SortMode = null,
    sort_direction: ?state.SortDirection = null,
    color: ?bool = null,
    hyperlink: ?bool = null,
    max_lines: ?u32 = null,
    note_column: ?u32 = null,
    open: []const state.StateEntry = &.{},
    close: []const state.StateEntry = &.{},
    show: []const state.StateEntry = &.{},
    hide: []const state.StateEntry = &.{},
    annotate: Notes = .{},
    passthrough: []const []const u8 = &.{},
};
const rules = .{ "open", "close", "show", "hide" };

// @big_o {"function":"settings.decode","id":"pb_load","n":"document bytes","work":"field bytes copied","model":"O(n)"}
pub fn decode(a: Allocator, bytes: []const u8) !state.StateFile {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const tmp = arena.allocator();
    const doc = try std.json.parseFromSliceLeaky(Document, tmp, bytes, .{ .duplicate_field_behavior = .@"error" });
    if (doc.version != 1 and doc.version != 2) return error.UnsupportedSettingsVersion;
    if (doc.annotate.version != doc.version) return error.InvalidAnnotationFormat;
    var sf = state.StateFile{
        .allocator = a,
        .default_state = doc.default,
        .default_state_set = doc.default != null,
        .depth = doc.depth,
        .sort_mode = doc.sort,
        .sort_direction = doc.sort_direction,
        .color_preference = doc.color,
        .hyperlink_preference = doc.hyperlink,
        .max_lines = doc.max_lines,
        .note_column = doc.note_column,
    };
    errdefer sf.deinit();
    if (doc.version == 1) sf.v1_source = try sf.dupeStr(bytes);
    inline for (rules) |key| {
        for (@field(doc, key)) |entry| {
            var e = entry;
            e.value = try sf.dupeStr(try text(tmp, e.value, false));
            if (e.comment) |c| e.comment = try sf.dupeStr(try text(tmp, c, false));
            try @field(sf, key ++ "_entries").append(a, e);
        }
    }
    var seen: std.StringHashMapUnmanaged(void) = .empty;
    for (doc.annotate.entries) |note| {
        const path = try text(tmp, note.path, false);
        if (doc.version == 1 and (try seen.getOrPut(tmp, path)).found_existing) return error.DuplicateAnnotation;
        const description = try text(tmp, note.description, false);
        if (std.mem.indexOfAny(u8, description, "\r\n") != null) return error.MultilineAnnotation;
        try sf.annotate_entries.append(a, .{ .path = try sf.dupeStr(path), .description = try sf.dupeStr(description) });
    }
    for (doc.passthrough) |line| try sf.passthrough_lines.append(a, try sf.dupeStr(try text(tmp, line, false)));
    return sf;
}

// @big_o {"function":"settings.encode","id":"pb_save","n":"entries","m":"maximum entry bytes","work":"sorting and encoding","model":"O(n*m*log(n+1))"}
pub fn encode(tmp: Allocator, sf: *const state.StateFile) ![]const u8 {
    return encodeVersion(tmp, sf, 2);
}

// @big_o {"function":"settings.encodeVersion","id":"pb_version","n":"entries","m":"maximum entry bytes","work":"sort and encode","model":"O(n*m*log(n+1))"}
fn encodeVersion(tmp: Allocator, sf: *const state.StateFile, version: u8) ![]const u8 {
    var doc = Document{
        .version = version,
        .default = sf.default_state,
        .depth = sf.depth,
        .sort = sf.sort_mode,
        .sort_direction = sf.sort_direction,
        .color = sf.color_preference,
        .hyperlink = sf.hyperlink_preference,
        .max_lines = sf.max_lines,
        .note_column = sf.note_column,
    };
    inline for (rules) |key| {
        const entries = try tmp.dupe(state.StateEntry, @field(sf, key ++ "_entries").items);
        std.mem.sort(state.StateEntry, entries, {}, state.entryLessThan);
        for (entries) |*e| {
            e.value = try text(tmp, e.value, true);
            if (e.comment) |c| e.comment = try text(tmp, c, true);
        }
        @field(doc, key) = entries;
    }
    const notes = try tmp.dupe(state.AnnotateEntry, sf.annotate_entries.items);
    std.mem.sort(state.AnnotateEntry, notes, {}, state.annotateLessThan);
    var previous: ?[]const u8 = null;
    for (notes) |*note| {
        if (previous) |path| {
            if (std.mem.eql(u8, path, note.path)) return error.DuplicateAnnotation;
        }
        previous = note.path;
        note.path = try text(tmp, note.path, true);
        note.description = try text(tmp, note.description, true);
    }
    doc.annotate = .{ .version = version, .entries = notes };
    const lines = try tmp.alloc([]const u8, sf.passthrough_lines.items.len);
    for (lines, sf.passthrough_lines.items) |*dest, line| dest.* = try text(tmp, line, true);
    doc.passthrough = lines;
    return std.json.Stringify.valueAlloc(tmp, doc, .{ .whitespace = .indent_2, .emit_null_optional_fields = false });
}

pub fn compatibility() bool {
    return std.mem.eql(u8, runtime.getEnv("DIRTREE_STATE_FORMAT") orelse "", "legacy");
}

// @big_o {"function":"settings.load","id":"settings_read","n":"file and path bytes","work":"input bytes","model":"O(n)"}
pub fn load(a: Allocator, path: []const u8) !state.StateFile {
    const modern = std.mem.endsWith(u8, path, current);
    const bytes = try std.Io.Dir.cwd().readFileAlloc(runtime.io(), path, a, .limited(if (modern) limit else 1024 * 1024));
    defer a.free(bytes);
    return if (modern) decode(a, bytes) else state.parseStateFile(a, bytes);
}

// @big_o {"function":"settings.resolve","id":"settings_path","n":"path bytes","work":"path construction","model":"O(n)"}
pub fn resolve(a: Allocator, dir: []const u8) !?[]const u8 {
    for ([_][]const u8{ current, legacy }) |name| {
        const path = try std.fs.path.join(a, &.{ dir, name });
        std.Io.Dir.cwd().access(runtime.io(), path, .{}) catch |err| {
            a.free(path);
            if (err == error.FileNotFound) continue;
            return err;
        };
        return path;
    }
    return null;
}

// @big_o {"function":"settings.local","id":"settings_local","n":"file and path bytes","work":"input bytes","model":"O(n)"}
pub fn local(a: Allocator, dir: []const u8) !state.StateFile {
    const path = try resolve(a, dir) orelse return .{ .allocator = a };
    defer a.free(path);
    return load(a, path);
}

// @big_o {"function":"settings.preserveV1","id":"backup_notes","n":"source bytes","work":"backup bytes","model":"O(n)"}
fn preserveV1(a: Allocator, dir: []const u8, source: []const u8) !void {
    const io = runtime.io();
    const cwd = std.Io.Dir.cwd();
    const path = try std.fs.path.join(a, &.{ dir, backup });
    const file = cwd.createFile(io, path, .{ .exclusive = true }) catch |err| switch (err) {
        error.PathAlreadyExists => {
            const stat = try cwd.statFile(io, path, .{ .follow_symlinks = false });
            if (stat.kind != .file) return error.SettingsBackupConflict;
            const retained = try cwd.readFileAlloc(io, path, a, .limited(limit));
            if (!std.mem.eql(u8, source, retained)) return error.SettingsBackupConflict;
            return;
        },
        else => return err,
    };
    errdefer cwd.deleteFile(io, path) catch {};
    defer file.close(io);
    try file.writeStreamingAll(io, source);
}

// @big_o {"function":"settings.save","id":"settings_write","n":"entries","m":"maximum entry bytes","work":"sorting and output","model":"O(n*m*log(n+1))"}
pub fn save(sf: *const state.StateFile, dir: []const u8, pid: u32) !void {
    var arena = std.heap.ArenaAllocator.init(sf.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const io = runtime.io();
    const cwd = std.Io.Dir.cwd();
    const old = compatibility();
    if (old) {
        if (try resolve(a, dir)) |source| {
            if (std.mem.endsWith(u8, source, current)) return error.SettingsAlreadyMigrated;
        }
    }
    const dest = try std.fs.path.join(a, &.{ dir, if (old) legacy else current });
    const tmp = try tempPathFor(a, dest, pid);
    var output = std.Io.Writer.Allocating.init(a);
    if (old) {
        try state.writeStateFile(sf, &output.writer);
    } else {
        const v1 = std.mem.eql(u8, runtime.getEnv("DIRTREE_STATE_FORMAT") orelse "", "v1");
        const encoded = try encodeVersion(a, sf, if (v1) 1 else 2);
        if (encoded.len + 1 >= limit) return error.SettingsTooLarge;
        var verified = try decode(a, encoded);
        verified.deinit();
        try output.writer.writeAll(encoded);
        try output.writer.writeByte('\n');
        if (!v1) {
            if (sf.v1_source) |source| try preserveV1(a, dir, source);
        }
    }
    const file = try cwd.createFile(io, tmp, .{ .exclusive = true });
    errdefer cwd.deleteFile(io, tmp) catch {};
    {
        defer file.close(io);
        try file.writeStreamingAll(io, output.written());
    }
    try cwd.rename(tmp, cwd, dest, io);
}

// @big_o {"function":"settings.tempPathFor","id":"temp_filename","n":"path bytes","work":"bytes copied","model":"O(n)"}
pub fn tempPathFor(a: Allocator, path: []const u8, pid: u32) ![]u8 {
    return std.fmt.allocPrint(a, "{s}.tmp.{d}", .{ path, pid });
}
