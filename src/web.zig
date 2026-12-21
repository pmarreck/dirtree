//! Single-use browser reactor. Only the synthetic tree can be scanned.
//! A fresh instance per request also bounds all arena and PCRE2 allocations.
const std = @import("std");
const cli = @import("main.zig");
const state = @import("state.zig");
const settings = @import("settings.zig");
const paths = @import("path_eval.zig");
const tree = @import("tree_render.zig");
const scan = @import("dir_scan.zig");
const a = std.heap.wasm_allocator;
const Str = []const u8;
const root = "~/orbit";
var input: [131072]u8 = undefined;
var result: Str = "";

const Request = struct {
    files: []const Str,
    saved: Str,
    args: []const Str,
};

const Reply = struct {
    code: u8 = 0,
    kind: enum { listing, saved, help, failure } = .listing,
    stdout: Str = "",
    stderr: Str = "",
    saved: Str = "",
    depth: u32 = 4,
    color: bool = true,
    notes: bool = true,
    git: Str = "",
    build: Str = "",
    assets: bool = false,
    probes: usize = 0,
};

export fn buffer() [*]u8 {
    return &input;
}
export fn output() [*]const u8 {
    return result.ptr;
}

// @big_o {"function":"web.run","id":"browser_cli","n":"request and result bytes, bounded workspace","work":"bytes transferred","model":"O(n)"}
export fn run(len: usize) usize {
    if (len > input.len) return 0;
    const reply = execute(input[0..len]) catch |err| failure(@errorName(err));
    result = std.json.Stringify.valueAlloc(a, reply, .{}) catch return 0;
    return result.len;
}

fn failure(message: Str) Reply {
    return .{ .code = 1, .kind = .failure, .stderr = message };
}

// @big_o {"function":"web.mode","id":"browser_rule","n":"literal rules","work":"hash probes","model":"O(1)","basis":"expected"}
fn mode(e: *paths.EffectiveState, path: Str) Str {
    const choice = e.evaluatePath(path, false, false, true, null, null);
    return if (choice.is_hidden) "--hide" else if (choice.is_closed) "--close" else "--open";
}

// @big_o {"function":"web.execute","id":"browser_view","n":"input bytes; fixed fixture, depth and rule limits","work":"argument and note processing","model":"O(n)"}
fn execute(raw: Str) !Reply {
    const request = try std.json.parseFromSliceLeaky(Request, a, raw, .{});
    scan.sample = request.files;
    var sf = if (request.saved.len == 0) state.StateFile{ .allocator = a } else try settings.decode(a, request.saved);
    var stdout = std.Io.Writer.Allocating.init(a);
    var stderr = std.Io.Writer.Allocating.init(a);
    const argv = try a.alloc([:0]const u8, request.args.len + 1);
    argv[0] = "dirtree";
    for (request.args, argv[1..]) |arg, *out| out.* = try a.dupeZ(u8, arg);
    var cfg = cli.CliConfig{};
    var reply = Reply{};
    switch (cli.parseArgs(a, try cli.expandShortFlagClusters(a, argv))) {
        .help => {
            try cli.printHelp(&stdout.writer);
            return .{ .kind = .help, .stdout = stdout.written() };
        },
        .help_subcommand => |verb| {
            try cli.printSubcommandHelp(&stdout.writer, verb);
            return .{ .kind = .help, .stdout = stdout.written() };
        },
        .err => |message| return failure(message),
        .view_usage => |u| {
            const usage = try std.fmt.allocPrint(a, "dirtree {s}", .{u.verb.syntax()});
            if (u.help) return .{ .kind = .help, .stdout = usage };
            return .{ .kind = .failure, .code = 2, .stderr = usage };
        },
        .annotate => |note| {
            if (!scan.exists(note.path)) return failure("Choose a path in the sample tree.");
            try cli.editNote(a, &sf, note.path, note.description);
            reply.kind = .saved;
        },
        .config => |options| {
            if (options.sort_mode == .modified)
                return failure("The sample has no modification times. Use --sort alpha.");
            if (options.html_output or options.hyperlinks or !std.mem.eql(u8, options.dir, "."))
                return failure("Use a local installation for other roots, hyperlinks or HTML.");
            inline for (.{ "open", "close", "show", "hide" }) |verb| {
                if (@field(options, verb ++ "_regexes").items.len > 0)
                    return failure("Use literal sample paths here. Patterns require a local installation.");
                for (@field(options, verb ++ "_literals").items) |path| {
                    if (!scan.exists(path)) return failure("Choose a path in the sample tree.");
                }
            }
            if (options.save_view) {
                try cli.editView(&sf, &options);
                reply.kind = .saved;
            } else cfg = options;
        },
        else => return failure("This command needs a local installation. Try --help."),
    }
    var effective = try paths.fromLocal(a, &sf);
    try cli.applyCliOverrides(a, &cfg, &effective);
    if (effective.invalid_regex != null) return failure("Invalid pattern.");
    cfg.no_icons = true;
    cfg.no_hyperlinks = true;
    cfg.force_decorated = true;
    if (cfg.sort_mode == null) cfg.sort_mode = .alpha;
    if (cfg.sort_direction == null) cfg.sort_direction = .asc;
    const render = tree.resolveRenderConfig(&cfg, &effective);
    if (cfg.show_config) {
        try paths.dumpEffectiveState(&stdout.writer, &effective);
        reply.kind = .help;
    } else {
        try tree.renderTree(a, &stdout.writer, &stderr.writer, root, &effective, null, null, render);
    }
    reply.probes = tree.sample_probes;
    reply.stdout = stdout.written();
    reply.stderr = stderr.written();
    reply.saved = if (reply.kind == .saved) try settings.encode(a, &sf) else request.saved;
    reply.depth = render.max_depth;
    reply.color = render.use_color;
    reply.notes = render.show_notes;
    reply.git = mode(&effective, ".git");
    reply.build = mode(&effective, "build");
    reply.assets = std.mem.eql(u8, mode(&effective, "assets"), "--hide");
    return reply;
}
