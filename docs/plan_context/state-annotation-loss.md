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

The Linux v1.1.2 release and the current saved command were replayed against the
227-note pre-recovery state (`libjxlz` commit `3f337cdc`'s parent), each in a
disposable filesystem. From the child, a saved depth wrote local settings and
left the root file byte-identical. From the root, the note block survived the
depth change. The current temporary flag did not create child state.
In a separate current-build replay, saving over a child state symlink to the
parent replaced the child link and left the parent target byte-identical.
The integration suite compares the full annotation block and a future-format
key through a depth change and a rewrite, using a synthetic 227-note fixture.
Removing the saved block in a disposable control run made that check fail.

The July 24 source (`1aad718`), which already had context-sensitive persistence,
also preserves the entire parent file byte-for-byte with the actual pre-loss
227-note input: interactive child `-d 3`, non-interactive child
`--persist -d 3`, and a child state symlink to the parent all save `depth=3`
locally. The symlink is replaced, not followed on write. The preserved damaged
file has 20 notes: 9 changed notes from the old set and 11 new notes, with no
unchanged old note. A depth-only write could not itself have created the new
notes or changed those descriptions.

Owner: the dirtree project. The blocker for root-cause sign-off is the lack of
a reproduction of the root truncation. Next: distinguish overlapping writers
and filesystem indirection from the verified single-writer path. Any write-side
guard must preserve tombstones and unknown passthrough lines and have a failing
test first.
