const std = @import("std");
const os = @import("builtin").os.tag;

/// Accept the first supported language in platform preference order. The
/// caller supplies the same parser used for environment locale codes.
pub fn preferred(comptime Locale: type, comptime parse: fn ([]const u8) ?Locale) ?Locale {
    return switch (os) {
        .macos => darwin(Locale, parse),
        .windows => windows(Locale, parse),
        else => null,
    };
}

fn darwin(comptime Locale: type, comptime parse: fn ([]const u8) ?Locale) ?Locale {
    const CFArray = opaque {};
    const CFString = opaque {};
    // Use the system framework at runtime so cross-builds don't need the SDK.
    const cf = std.c.dlopen("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", .{ .NOW = true, .LOCAL = true }) orelse return null;
    defer _ = std.c.dlclose(cf);
    const copy = symbol(cf, "CFLocaleCopyPreferredLanguages", fn () callconv(.c) ?*const CFArray) orelse return null;
    const count = symbol(cf, "CFArrayGetCount", fn (*const CFArray) callconv(.c) c_long) orelse return null;
    const at = symbol(cf, "CFArrayGetValueAtIndex", fn (*const CFArray, c_long) callconv(.c) ?*const CFString) orelse return null;
    const get = symbol(cf, "CFStringGetCString", fn (*const CFString, [*]u8, c_long, u32) callconv(.c) u8) orelse return null;
    const release = symbol(cf, "CFRelease", fn (*const anyopaque) callconv(.c) void) orelse return null;
    const preferences = copy() orelse return null;
    defer release(preferences);

    const utf8 = 0x08000100; // kCFStringEncodingUTF8
    const len = count(preferences);
    var i: c_long = 0;
    while (i < len) : (i += 1) {
        const value = at(preferences, i) orelse continue;
        var bytes: [128]u8 = undefined;
        if (get(value, &bytes, bytes.len, utf8) == 0) continue;
        if (std.mem.indexOfScalar(u8, &bytes, 0)) |end| {
            if (parse(bytes[0..end])) |locale| return locale;
        }
    }
    return null;
}

fn symbol(handle: *anyopaque, name: [*:0]const u8, comptime Signature: type) ?*const Signature {
    return @ptrCast(@alignCast(std.c.dlsym(handle, name) orelse return null));
}

extern "kernel32" fn GetUserPreferredUILanguages(u32, *u32, ?[*]u16, *u32) callconv(.winapi) i32;

fn windows(comptime Locale: type, comptime parse: fn ([]const u8) ?Locale) ?Locale {
    const mui_language_name = 0x8;
    var languages: u32 = 0;
    var len: u32 = 0;
    if (GetUserPreferredUILanguages(mui_language_name, &languages, null, &len) == 0 or len < 2 or len > 32768) return null;
    const allocator = std.heap.page_allocator;
    const units = allocator.alloc(u16, len) catch return null;
    defer allocator.free(units);
    if (GetUserPreferredUILanguages(mui_language_name, &languages, units.ptr, &len) == 0 or len > units.len) return null;
    return parseWindows(Locale, parse, units[0..len]);
}

fn parseWindows(comptime Locale: type, comptime parse: fn ([]const u8) ?Locale, units: []const u16) ?Locale {
    if (units.len < 2 or units[units.len - 2] != 0 or units[units.len - 1] != 0) return null;
    var entries = std.mem.splitScalar(u16, units, 0);
    while (entries.next()) |entry| {
        if (entry.len == 0) break;
        var bytes: [128]u8 = undefined;
        const len = std.unicode.utf16LeToUtf8(&bytes, entry) catch continue;
        if (parse(bytes[0..len])) |locale| return locale;
    }
    return null;
}

test "Windows OS language list skips unsupported languages and honors order" {
    const Test = struct {
        const Locale = enum { en, fr };
        fn parse(text: []const u8) ?Locale {
            if (std.mem.eql(u8, text, "fr-CA")) return .fr;
            if (std.mem.eql(u8, text, "en-US")) return .en;
            return null;
        }
    };
    const list = std.unicode.utf8ToUtf16LeStringLiteral("xx-XX\x00fr-CA\x00en-US\x00");
    try std.testing.expectEqual(Test.Locale.fr, parseWindows(Test.Locale, Test.parse, list[0 .. list.len + 1]));
    try std.testing.expectEqual(null, parseWindows(Test.Locale, Test.parse, list));
    try std.testing.expectEqual(null, parseWindows(Test.Locale, Test.parse, &.{ 0, 0 }));
}

test "native preferred languages adapter supplies a language tag" {
    if (os != .macos and os != .windows) return error.SkipZigTest;
    const Test = struct {
        fn accept(text: []const u8) ?bool {
            return if (text.len >= 2 and std.ascii.isAlphabetic(text[0]) and std.ascii.isAlphabetic(text[1])) true else null;
        }
    };
    try std.testing.expectEqual(true, preferred(bool, Test.accept));
}
