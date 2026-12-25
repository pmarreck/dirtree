# dirtree
[![CI](https://github.com/pmarreck/dirtree/actions/workflows/ci.yml/badge.svg)](https://github.com/pmarreck/dirtree/actions/workflows/ci.yml) [![Mechatron Prime CI](https://img.shields.io/endpoint?url=https%3A%2F%2Fthelio-nixos.tail66c90.ts.net%2Fbadges%2Fdirtree.json&style=for-the-badge)](https://thelio-nixos.tail66c90.ts.net/mechatron-prime/)

**Show teammates where the code lives without making them sift through build output.**
Use the `dirtree` CLI or interactive TUI to collapse directories, hide clutter
and annotate paths. Share the view in `.dirtree-state.pb.json`. Fold `.git` and `build`,
then point a new contributor straight to the orbital math.

```sh
dirtree close .git build
dirtree annotate src/orbit.zig "Orbital mechanics"
dirtree --sort alpha --asc --no-icons --decorated --no-hyperlinks
```

![A smaller orbit example with build collapsed and src/orbit.zig labeled Orbital mechanics](assets/images/overview.png)

[Try a larger tree in your browser](https://pmarreck.github.io/dirtree/README.html). Hide `.git`, open `build`, or run `dirtree note README.md 'The README'`. Demo notes last until Reset or reload.

<details>
<summary>Compare open, closed and annotated views</summary>

<table><tr>
<td align="center"><strong>Opened</strong></td>
<td align="center"><strong>Closed</strong></td>
</tr><tr>
<td><picture><source srcset="assets/images/open.jxl" type="image/jxl" /><img src="assets/images/open.png" alt="dirtree with directories opened" /></picture></td>
<td><picture><source srcset="assets/images/closed.jxl" type="image/jxl" /><img src="assets/images/closed.png" alt="dirtree with directories closed" /></picture></td>
</tr><tr>
<td colspan="2" align="center"><strong>With annotations</strong></td>
</tr><tr>
<td colspan="2"><picture><source srcset="assets/images/annotations.jxl" type="image/jxl" /><img src="assets/images/annotations.png" alt="dirtree showing per-path annotations rendered as dim inline comments" /></picture></td>
</tr></table>

</details>

## Use case

- Capture and persist the "interesting" parts of a repository's structure by closing noisy directories or hiding file types you rarely need.
- Share tree snapshots that match what you normally see locally, so collaborators (human or AI) have the same mental model of the project layout.
- Switch between a decorated tree (with icons, hyperlinks, colors) and a simplified, glyph-free output that's LLM-friendly.

## Download

Pre-built binaries are attached to each [release](https://github.com/pmarreck/dirtree/releases). Grab the one for your platform:

| Platform                | Binary                                                                                                                  |
|-------------------------|-------------------------------------------------------------------------------------------------------------------------|
| macOS (Apple Silicon)   | [dirtree-aarch64-macos](https://github.com/pmarreck/dirtree/releases/latest/download/dirtree-aarch64-macos)             |
| macOS (Intel)           | [dirtree-x86_64-macos](https://github.com/pmarreck/dirtree/releases/latest/download/dirtree-x86_64-macos)               |
| Linux (x86_64, musl)    | [dirtree-x86_64-linux-musl](https://github.com/pmarreck/dirtree/releases/latest/download/dirtree-x86_64-linux-musl)     |
| Linux (aarch64, musl)   | [dirtree-aarch64-linux-musl](https://github.com/pmarreck/dirtree/releases/latest/download/dirtree-aarch64-linux-musl)   |

Then make it executable and put it on your `PATH`:

```bash
chmod +x dirtree-*
sudo mv dirtree-* /usr/local/bin/dirtree
```

Bleeding-edge rolling builds from every push to `yolo` are at the [`latest` prerelease](https://github.com/pmarreck/dirtree/releases/tag/latest) (same filenames, different tag).

## Features

- **Persistent state per directory** via `.dirtree-state.pb.json` (versioned PB JSON):
  - Default directory state (`opened`/`closed`).
  - Explicit open/close rules.
  - Show/hide filters for literals and regex patterns.
  - Per-path annotations (one-line descriptions rendered inline as `# comment` in dim text).
  - Reads legacy key/value files without rewriting them on a listing. Run `dirtree rewrite-settings` to save the current format.
- **Flexible matching**
  - Regexes operate on full relative paths, enabling scoped rules like `src/.*_test`.
  - Literal paths allow quick toggling of individual files or directories.
- **Runtime toggles**
  - `--show-hidden` temporarily reveals everything hidden by config.
  - Hidden directories/files are counted and summarized after each run (decorated mode uses dim italics; simple mode prints plain text).
- **Decorated vs simple output**
  - Decorated mode renders Nerd Font icons, ANSI colors, and OSC8 hyperlinks whenever stdout is a TTY or you force it with `--decorated`. Color defaults **on** for terminal output and **off** otherwise; an explicit `--color` still forces color through a pipe. When dirtree detects a pipe, it automatically falls back to monochrome icons and no hyperlinks for log-friendly output unless you opt in via `--decorated` or `PIPED_STDOUT=0`.
  - When an entry has a note, the OSC8 hyperlink spans the whole entry **including its note**, so hovering anywhere on the line highlights it end-to-end (and clicking opens the file/dir). In **WezTerm** links highlight on plain hover; in **Ghostty** hold **⌘** (Ctrl on Linux) to highlight/click. Symlinks keep their name and ` -> target` as separate links, so their note sits just outside the link.
  - Simple mode keeps the same tree connectors and monochrome icons but strips ANSI color/hyperlink sequences so LLMs or diff tools get a stable, plaintext-friendly listing (toggle glyphs with `--no-icons`).
  - Auto-simple mode can kick in for non-TTY outputs via `DIRTREE_AUTO_SIMPLE`.
  - Prefer decorating or simplifying via environment? Set `DIRTREE_SIMPLE=1` or `DIRTREE_DECORATED=1` to force either mode without changing scripts.
- **Deterministic decoration toggles**
  - `--no-color`/`--color`, `--no-hyperlinks`/`--hyperlinks`, and `--no-icons` affect the current run. Use `dirtree color on` or `dirtree color off` to save a color preference.
- **SCM awareness**
  - When a Git or Jujutsu repo is detected, paths reported as modified/untracked are forced visible and opened even if state rules would hide them. Because of this, `--hide`-ing a path that's in the current working-copy changeset is a no-op — it stays visible — and the summary reports how many were kept (e.g. `1 file not hidden due to inclusion in the current git/jj changeset`), so the behavior isn't silently surprising. In a colocated repo (both `.git` and `.jj`), **jj's changeset governs**. Set `DIRTREE_SCM_CHANGES_STAY_HIDDEN_OR_CLOSED=1` to opt out.
- **CLI conveniences**
  - `--open`, `--close`, `--show`, `--hide` accept multiple values and regexes using the `/pattern/` form.
  - Regex negation composes in two ways that can surprise you: the `!/pattern/` prefix matches the *inverse*, and a leading `(?!...)` lookahead is itself a negation — stacking both (e.g. `--hide '!/^(?!keep).*/'`) double-negates and does the opposite of what it reads like. dirtree prints a one-line note when a `--hide`/`--show` rule uses either form. For "focus on one path," prefer `--only PATH` (one-shot, nothing persisted) or a positive `--show /pattern/`; remember show rules win over hide. When rules get tangled, `.dirtree-state.pb.json` is plain text you can hand-edit.
  - `--default opened|closed` sets the starting folder view. Use `--depth N` to limit descent and `--sort` to change ordering.
  - `--test` hook to run the bash test suite.
  - `--no-icons` (current run) and `--no-color` / `--no-hyperlinks` (context-sensitive presentation settings; restore with `--color` / `--hyperlinks`) disable individual decorations when you truly need plain text.
  - `dirtree annotate PATH "description"` (alias `note`) persists a one-line note about a file or directory; pass an empty string to clear it. Notes display inline next to the entry as a dim `# comment`. Notes are also inherited from parent `.dirtree-state.pb.json` files, with the closer file overriding.
  - `dirtree orphaned-notes [DIR]` lists notes in the current directory's `.dirtree-state.pb.json` whose target paths no longer exist; `dirtree purge-orphaned-notes [DIR]` removes them (reporting each one). After any listing, dirtree also prints a one-line stderr warning when such orphaned notes exist — suppress it for a run with `--no-orphan-warning`.
  - Notes are shown by default. Hide them for a run with `--no-notes` (or set `DIRTREE_HIDE_NOTES=1` to hide by default); `--show-notes` forces them back on, overriding the env var. This is display-only and never persisted.
  - Notes align to a common gutter by default (capped at column 40, tunable per directory by setting `"note_column": N` in `.dirtree-state.pb.json`) so a densely-annotated tree stays readable; a name longer than the cap keeps a single-space margin before its note. Use `--notes inline` for the older ragged placement (`--notes aligned` is the default).
  - `--notes-leader` draws dim middle-dot leaders from each name across to its aligned note, making it easy to follow a row by eye (and, since the leaders sit inside the OSC8 link, the hover-underline traces the same path).
  - If a directory name looks like a flag or a subcommand (e.g. `--config` or `annotate`), force it to be read as the path: `dirtree --path <name>` (alias `-p`), or use the standard end-of-options separator `dirtree -- <name>` — everything after `--` is treated as the path, never as a flag or subcommand (so `dirtree -- --path` even lists a directory literally named `--path`).
- **Safety niceties**
  - Number of hidden directories/files logged to stderr so you know what's filtered out.
  - Conflicting rules (e.g., same regex in open/close) surface as errors.
  - Unknown lines in the state file are preserved on rewrite.
- **HTML output** (`--html`)
  - Render the tree as a single self-contained `.html` file: a dark-themed, collapsible `<details>` tree (no JS) with embedded Nerd Font icons, `file://` links, and inline notes. Bare `--html` opens it in your browser when interactive and streams to stdout when piped. See [HTML output](#html-output).
- **Cross-platform**
  - Native Zig binary with zero runtime dependencies. Cross-compiles to macOS, Linux, and Windows from any host.

## HTML output

`dirtree --html` renders the same stateful tree as a **single, self-contained `.html` file** — a dark-themed, collapsible tree built on native `<details>`/`<summary>` (no JavaScript), with embedded Nerd Font icons (an MIT-licensed subset, so no external font is required), `file://` links on names, and inline notes. Opened directories render expanded; closed ones render collapsed-but-expandable.

| Command | Output |
| --- | --- |
| `dirtree --html` (in a terminal) | writes a temp file and opens it in your browser (`$BROWSER`, else `open`/`xdg-open`) |
| `dirtree --html` (piped/redirected) | streams the HTML to stdout, e.g. `dirtree --html > tree.html` |
| `dirtree --html -` | HTML to stdout (explicit) |
| `dirtree --html tree.html` | writes to `tree.html` (the target directory stays the trailing positional) |
| `dirtree --format html …` | alias for `--html`, accepting the same optional target |

Add `--no-icons` (drop the Nerd Font glyphs) and/or `--no-hyperlinks` (drop the `file://` links) for portable output you can embed elsewhere.

### Interactive preview

Because the output is native `<details>`/`<summary>`, it renders **right here on GitHub**. The tree below is real `dirtree --html --no-icons --no-hyperlinks --no-notes` output of this repo's `src/` folder — click a folder to fold/unfold it:

<details open>
<summary>📂 <code>dirtree/src</code> — a live, foldable tree (GitHub renders it natively; click any folder)</summary>
<div class="dt-file">main.zig</div>
<details><summary class="dt-dir">i18n</summary><div class="dt-file">yo.zig</div><div class="dt-file">bs.zig</div><div class="dt-file">bn.zig</div><div class="dt-file">bg.zig</div><div class="dt-file">es.zig</div><div class="dt-file">el.zig</div><div class="dt-file">en.zig</div><div class="dt-file">ja.zig</div><div class="dt-file">fil.zig</div><div class="dt-file">th.zig</div><div class="dt-file">ta.zig</div><div class="dt-file">tr.zig</div><div class="dt-file">ro.zig</div><div class="dt-file">ru.zig</div><div class="dt-file">zh_hans.zig</div><div class="dt-file">zh_hant.zig</div><div class="dt-file">hi.zig</div><div class="dt-file">ha.zig</div><div class="dt-file">he.zig</div><div class="dt-file">hr.zig</div><div class="dt-file">hu.zig</div><div class="dt-file">mk.zig</div><div class="dt-file">ko.zig</div><div class="dt-file">km.zig</div><div class="dt-file">pa.zig</div><div class="dt-file">pl.zig</div><div class="dt-file">ps.zig</div><div class="dt-file">uk.zig</div><div class="dt-file">ur.zig</div><div class="dt-file">sr.zig</div><div class="dt-file">sq.zig</div><div class="dt-file">sw.zig</div><div class="dt-file">sv.zig</div><div class="dt-file">pt_br.zig</div><div class="dt-file">sl.zig</div><div class="dt-file">am.zig</div><div class="dt-file">ar.zig</div><div class="dt-file">az.zig</div><div class="dt-file">fa.zig</div><div class="dt-file">fi.zig</div><div class="dt-file">fr.zig</div><div class="dt-file">de.zig</div><div class="dt-file">da.zig</div><div class="dt-file">it.zig</div><div class="dt-file">is.zig</div><div class="dt-file">id.zig</div><div class="dt-file">ig.zig</div><div class="dt-file">nl.zig</div><div class="dt-file">nb.zig</div><div class="dt-file">vi.zig</div><div class="dt-file">strings.zig</div><div class="dt-file">cli_aliases.zig</div><div class="dt-file">mod.zig</div></details>
<details><summary class="dt-dir">assets</summary><div class="dt-file">NOTICE-nerd-font.md</div><div class="dt-file">symbols-nerd-font-subset.woff2</div></details>
<div class="dt-file">html_font.zig</div>
<div class="dt-file">html_render.zig</div>
<div class="dt-file">tree_render.zig</div>
<div class="dt-file">threshold_writer.zig</div>
<div class="dt-file">state.zig</div>
<div class="dt-file">ansi.zig</div>
<div class="dt-file">dir_scan.zig</div>
<div class="dt-file">update_check.zig</div>
<div class="dt-file">scm.zig</div>
<div class="dt-file">regex.zig</div>
<div class="dt-file">pcre2.zig</div>
<div class="dt-file">path_eval.zig</div>
<div class="dt-file">icons.zig</div>
<div class="dt-file">runtime.zig</div>
</details>

> The preview above is intentionally plain — GitHub strips CSS, fonts, and `class` attributes from README HTML, so only the collapsible structure survives. For the full experience (dark theme, Nerd Font icons, colors, and inline notes) [**download `docs/example.html`**](docs/example.html) and open it in a browser, view it [**rendered live via htmlpreview**](https://htmlpreview.github.io/?https://github.com/pmarreck/dirtree/blob/yolo/docs/example.html), or just run `dirtree --html`.

## Dependencies

**None at runtime.** `dirtree` is a self-contained native binary.

Build dependency: Nix with flakes enabled. The flake supplies the pinned Zig toolchain.

## Getting started

```bash
# Build from source
./build

# Generate a tree with defaults
dirtree

# Browse the tree interactively or capture a picked path
picked=$(dirtree tui)

# Collapse vendor and hide .log files for this listing only
dirtree --close vendor --hide '/\.log$/'

# Temporarily show everything that is hidden
dirtree --show-hidden

# Annotate a file (or directory) — appears inline as a dim '# comment'
dirtree annotate src/main.zig "CLI entry point"
dirtree note     src/state.zig "INI-MA parser/writer"  # 'note' is a synonym
dirtree annotate src/main.zig ""                       # clears the note
```

### Using Nix

```bash
# Enter dev shell with Zig
nix develop

# Or build directly
nix build
./result/bin/dirtree
```

`./build` prints a one-line warning (never blocks) if the `nixpkgs` pinned in `flake.lock` is more than 7 days old, with a suggested `nix flake update`. Tune the threshold with `FLAKE_LOCK_STALE_DAYS=N`, or set it to `0` to silence the check.

On Linux and Apple Silicon macOS, `./build` publishes `bin/<PLATFORM>/dirtree`
as a relative link to a retained Nix output. If `$PLATFORM` is set, it must match
the native Nix system; otherwise the build derives it. Add `bin/<PLATFORM>/` to
your PATH ahead of any legacy `zig-out/bin` entry. `./build --debug` builds a
separate binary without changing the command on PATH. Windows targets are not
published by this native Nix wrapper.

Saved commands write `.dirtree-state.pb.json` in the current directory. Commit or share those files to share your view. Listing the tree never writes settings, regardless of where the output goes.

**Migrating an existing tree.** A listing reads the local `.dirtree-state` if no
`.dirtree-state.pb.json` exists. The next saved command (or `dirtree rewrite-settings`)
imports that directory only. The original stays untouched as a rollback copy.
Each ancestor chooses its own file independently. To roll back, move the new file
aside first. Older binaries cannot see newer edits. Set `DIRTREE_STATE_FORMAT=legacy`
before saving in an unmigrated directory to keep writing the old format. This
mode refuses to write over a migrated view.

**Version 2** maps relative paths directly to descriptions. An empty
description suppresses an inherited note. For example:

```json
{
  "version": 2,
  "annotate": {
    "README.md": "Start here",
    "docs/ˮdraftˮ.md": "Review the ˮdraftˮ",
    "src/main.zig": ""
  }
}
```

Dirtree uses PB text for **both** the path and description: `⧷` means
backslash and `ˮ` means double quote. A literal replacement glyph is prefixed
with U+F000. [pb-json](https://github.com/pmarreck/pb_json) converts string
values only. It leaves the encoded path keys under `annotate` alone, so use
`dirtree note PATH DESCRIPTION` to edit them. All other keys are plain JSON.

Version 1 annotation arrays still load. On the first save or
`dirtree rewrite-settings`, dirtree preserves the original as
`.dirtree-state.pb.json.v1.bak`. If that backup contains different data,
move it aside first. To use the current notes with a version 1 reader, run
`DIRTREE_STATE_FORMAT=v1 dirtree rewrite-settings`. Keep that variable set
for subsequent saves in the old format. Duplicate paths, unknown fields,
invalid PB text and unsupported versions stop the save.

The repo includes `dirtree-state.suggested-default-home-dir`, a sample config you can copy to `$HOME/.dirtree-state` if you want global defaults that apply to every subdirectory beneath your home directory. Feel free to tweak it to match your own "baseline" structure before adopting it.

### Interactive tree

`dirtree tui` opens the current directory in a full-screen terminal view. Scroll
with the wheel, arrows, or Page Up/Down. Double-click a directory (or press
Enter) to toggle it and save the change. Double-click a file to print its
absolute path and exit. Right-click a row, or select it and press `m`, for
**Hide**, **Open**, **Close** (directories), and **Return this path**.

Hide saves a rule; it never deletes the item. Open launches the default app for
a file or expands and saves a directory. Explicit directory opens can expand
one level past the depth limit in the TUI. `q` or Escape exits without a path;
Escape dismisses an open menu first. Only the selected path goes to stdout.
The TUI honors explicit local Hide and Close rules even for SCM-modified
entries; the ordinary listing keeps its existing SCM behavior.

### Persistence, sorting, and depth

- Use `--open` (`-o`), `--close` (`-c`), `--show` (`-s`), and `--hide` (`-H`) for one listing. Use `open` (`o`), `close` (`c`), `show` (`s`), and `hide` (`h`) to save rules. Pass one command per invocation. Path commands accept several operands, and `dirtree hide -- -scratch` accepts a path starting with a dash.
- Use `dirtree depth 3` or `dirtree depth=3` to save depth. Use `--depth 3` or `--depth=3` for one listing. The default depth is 4. Opening a directory still respects the depth limit.
- Use `dirtree color on`, `dirtree color off`, or `dirtree default opened|closed` to save those preferences. Other saved preferences can be edited in `.dirtree-state.pb.json`. Run `dirtree rewrite-settings` to rewrite the local state in the current format.
- The retired `--temp`, `--persist`, and `--save` flags return a usage error with replacement commands.
- `--sort MODE` accepts `modified` (default, newest-first) or `alpha` (lexicographic). Pair it with `--asc` or `--desc` to flip the direction.
- The stderr footer names the parent state file for inherited settings used in a listing. Local settings can override them. The footer uses dim italics when stderr is a terminal.

### Mode environment variables

- `DIRTREE_SIMPLE=1` forces simple mode without passing `--simple`.
- `DIRTREE_DECORATED=1` behaves like `--decorated`, keeping colors, hyperlinks, and glyphs even when piping dirtree's output.
- `DIRTREE_AUTO_SIMPLE=1` automatically switches to simple mode whenever stdout isn't a TTY.
- `PIPED_STDOUT=0|1` overrides display decoration detection in non-interactive contexts (e.g., `PIPED_STDOUT=0` restores hyperlinks and contextual color for tests).

### Localization

dirtree ships fully localized across **50 locales** (`am ar az bg bn bs da de el en es fa fi fil fr ha he hi hr hu id ig is it ja km ko mk nb nl pa pl ps pt_br ro ru sl sq sr sv sw ta th tr uk ur vi yo zh_hans zh_hant`) — spanning the European tech-belt (Dutch, plus the Nordics: Swedish, Norwegian, Danish, Finnish, Icelandic), Traditional Chinese, Indonesian, the Balkans, South Asia, and deliberately under-served languages where the tool may be among the first CLI to greet users in their own language: Hausa, Amharic, Yoruba, Igbo, and Filipino. Pick one with `--lang CODE` (case-insensitive — `DE`, `de`, and `PT_BR` all work; an unknown code is a hard error, even alongside `--help`). It also auto-detects from `LC_MESSAGES`/`LANG`, and folds Chinese by region/script — `zh`/`zh_CN`/`zh_SG` → Simplified, `zh_TW`/`zh_HK`/`zh_MO`/`*-Hant` → Traditional. Flag names are localized too and all aliases work in any locale — e.g. German `--tiefe`/`--nur`/`--verbergen` alongside the canonical `--depth`/`--only`/`--hide`. In a non-English locale, `--help` renders a middle column showing each option's localized aliases, and lists every available language code under the `--lang` entry. Invoking a localized alias even infers the language all by itself — `dirtree --hilfe` prints help in German, no `--lang` needed (explicit `--lang` and `LC_MESSAGES`/`LANG` still win).

When no explicit locale is set, macOS and Windows use the first supported
language in your OS display-language preferences. An explicit `C` or `POSIX`
locale still selects English. Linux uses English when unset.

Two guarantees worth calling out:

- **Completeness is enforced at compile time.** Every localized string is a struct field with no default, so a locale that omits any string fails the build (`error: missing struct field`). Incomplete translations cannot ship.
- **Error messages are bilingual.** In a non-English locale, every error appends the English original in parentheses — e.g. `Fehler: --depth erfordert ein numerisches Argument (en: Error: --depth requires a numeric argument)` — so you can still search or report it.

### Version and update checking

`dirtree --version` prints the version number and, if the local cache says a newer release exists, a yellow `Update available: vX.Y.Z` line. No network call is made on this path — the cache is refreshed by `--version-check`.

`dirtree --version-check` hits the GitHub releases API once and:
- updates the cache (success or failure),
- prints `Update available`, `Up to date.`, or "ahead of latest" accordingly,
- exits non-zero on network failure and prints the error to stderr.

The cache lives at `${XDG_CACHE_HOME:-$HOME/.cache}/dirtree/update_check`. It's refreshed automatically once per UTC day, or whenever the binary's mtime changes (i.e., after an install). Failed checks back off exponentially (1s, 2s, 4s, …, capped at one day) so a network outage doesn't slow every invocation. Set `DIRTREE_UPDATE_URL` to override the endpoint (useful for tests).

Respecting `NO_COLOR` is automatic.
## Tests

Run all tests (Zig unit tests, Bash integration tests, and build-tooling checks):

```bash
./test
```

The suite covers CLI flags, persistence, migration, SCM overrides, hidden summaries, TUI input and the simple and decorated output modes.

It also builds the interactive README, runs Elm tests and review, and compares
288 WebAssembly listings with native output. The page runs the actual Zig
command parser and renderer on a virtual project. Saved edits live only
in the page's memory, as PB JSON. No files or shell are exposed.
To preview it, run `nix build .#pages -o .pages-site` and open
`.pages-site/README.html`. With Node.js and Chromium on your PATH, run
`node tests/pages-browser.mjs` to exercise the controls and fallbacks.

## Architecture

The current Zig implementation renders trees natively without any external dependencies.
