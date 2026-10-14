# i18n follow-ups

Phase 6.7 remains the next authorized locale-selection milestone. Add narrow
macOS `CFLocaleCopyPreferredLanguages` and Windows
`GetUserPreferredUILanguages` adapters only after the pure fallback-selection
contract is covered. Explicit `C`/`POSIX` environment choices must remain
English and must not fall through to OS preferences.

The annotate error family remains English in multiple catalogs and needs the
project's bilingual localized-plus-English error format. The `yo`, `ig`, `ps`,
and `km` persistence/help prose still lacks reliable native review. `km.zig`
also has pre-existing terminology and replacement-character defects. Dirtree's
glob-to-PCRE2 grammar is shared with fsearch, so changes require coordinated
tests in both projects.
