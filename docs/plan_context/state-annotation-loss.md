# State annotation-loss investigation

The 2026-07-30 libjxlz report described a root `.dirtree-state` shrinking from
227 annotations to 20 after a persisted depth change from a child directory,
alongside a new child state file containing only `depth=3`. The preserved
damaged artifact is `inbox/2026-07-30-libjxlz-damaged-dirtree-state.txt`.

The current implementation intentionally writes presentation settings to the
directory being rendered. A controlled single-process reproduction creates the
child state file but preserves all parent annotations and renders them through
inheritance. Root-loss reproduction remains open. Investigate parser failures,
concurrent writers, symlink replacement, and stale-binary/version differences
before choosing a complete repair. Commit `f167a62` removes the shared
`.dirtree-state.tmp` collision by using a PID-qualified temporary path in all
three state writers. The original root-loss scenario still needs a direct
regression test and root-cause confirmation. Any further write-side guard must
preserve tombstones and unknown passthrough lines and must be tested before
implementation.
