# State annotation-loss investigation

The 2026-07-30 libjxlz report described a root `.dirtree-state` shrinking from
227 annotations to 20 after a persisted depth change from a child directory,
alongside a new child state file containing only `depth=3`. The preserved
damaged artifact is `inbox/2026-07-30-libjxlz-damaged-dirtree-state.txt`.

The historical `-d` flag could save a setting; since `ce0369d`, it cannot write
state. The equivalent saved command is `dirtree depth N`, which writes only
the current directory's state. A controlled single-process reproduction
created a child state file but preserved all parent annotations. Commit
`f167a62` removes the shared
`.dirtree-state.tmp` collision by using a PID-qualified temporary path in all
three state writers. Neither change establishes the cause of the original loss.

Owner: the dirtree project. The blocker for root-cause sign-off is the lack of
a reproduction of the root truncation. Next: test the original state in an
isolated fixture and distinguish parser failures, concurrent writers, symlink
replacement, and version differences. Any write-side guard must preserve
tombstones and unknown passthrough lines and have a failing test first.
