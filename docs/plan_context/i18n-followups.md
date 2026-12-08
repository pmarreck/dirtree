# i18n follow-ups

Phase 6.7 locale selection is implemented in `211ce42` with macOS
`CFLocaleCopyPreferredLanguages` and Windows `GetUserPreferredUILanguages`.
The pure tests verify that an explicit `C`/`POSIX` choice stays English and
never calls the OS adapter. Both Windows targets cross-build. The native
smoke test passed on the Apple Silicon CI runner; native Windows execution
remains unverified.

The annotate error family needs the project's bilingual localized-plus-English
error format. Of 196 non-English catalog entries for the four argument errors,
84 are still English-only: all four in `ar az de el es fa fr he hu it ja km ko
pl pt_br ro ru tr uk vi zh_hans`. The write-failure diagnostic is separately
hardcoded in the annotate command. Test exact English shadows and use
independent terminology/reference review before claiming translations are done.

The `yo`, `ig`, `ps`, and `km` persistence/help prose still lacks reliable
native review. `km.zig`
also has pre-existing terminology and replacement-character defects. Dirtree's
glob-to-PCRE2 grammar is shared with fsearch, so changes require coordinated
tests in both projects.
