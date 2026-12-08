# dirtree plan

Open work only. Completed history is in `docs/PLAN_LOG.md`; background belongs
in `docs/plan_context/`.

## Active work

- [x] Report inherited settings and rules that affect the rendered tree and explain how to override them locally. (id: 01a24779b0ee739da95dd713299067fa, done: 2026-12-05T14:09:00-05:00, commit: ce0369d)
- [x] Introduce one persistent open/close/show/hide/depth/color command per invocation, with short path-rule aliases, both depth value spellings, temporary view flags, and guidance for retired persistence options. (id: 01a24779b0ef76398a118a343ed2eef8, done: 2026-12-05T14:09:00-05:00, commit: ce0369d)
- [x] Isolate state-writer temporary files by process ID so concurrent writers cannot collide. (done: 2026-10-14T14:45:00-04:00, commit: f167a62, id: 01a13bbb67e070008019c5966bd1a89f)
- [ ] Reproduce and fully fix annotation-loss/state-rewrite regression; add a direct regression test. (context: docs/plan_context/state-annotation-loss.md, id: 01a249ce2a2e7714a449d527ca3e115e)
- [x] Add macOS and Windows platform locale adapters with pure fallback-selection tests. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a3470ceaa9dc78c06c9c823, done: 2026-12-07T23:44:41.024235624-05:00, commit: 211ce42)
- [ ] Translate the annotate error family under the bilingual-error rule. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a39798a920341006e6e452f)
- [ ] Verify the TUI on a native Windows console, including mouse delivery and terminal restoration. (context: docs/plan_context/tui.md, id: 01a253b0d3e877938bc5fb1d7e9dc4df, blocker: native Windows console needed)

## Deferred review

- [ ] Obtain native review for `yo`, `ig`, `ps`, and `km` locale prose. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a3f7eeab8dc9520a8d9746c)
- [ ] Repair the pre-existing Khmer catalog corruption. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a457ef4a290160387eefe5e)
- [x] Record how dirtree glob changes must be coordinated with fsearch. Dirtree owns the shared grammar; changes need deterministic tests in both projects. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a4d73df8b586c18ab5415a3, commit: f70fe9c, done: 2026-12-06T00:23:48.630633174-05:00)
