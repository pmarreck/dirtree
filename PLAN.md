# dirtree plan

Open work only. Completed history is in `docs/PLAN_LOG.md`; background belongs
in `docs/plan_context/`.

## Active work

- [x] Report inherited settings and rules that affect the rendered tree and explain how to override them locally. (id: 01a24779b0ee739da95dd713299067fa, done: 2026-12-05T14:09:00-05:00, commit: ce0369d)
- [x] Introduce one persistent open/close/show/hide/depth/color command per invocation, with short path-rule aliases, both depth value spellings, temporary view flags, and guidance for retired persistence options. (id: 01a24779b0ef76398a118a343ed2eef8, done: 2026-12-05T14:09:00-05:00, commit: ce0369d)
- [ ] Reproduce and fully fix annotation-loss/state-rewrite regression; add a direct regression test. (context: docs/plan_context/state-annotation-loss.md, id: 01a249ce2a2e7714a449d527ca3e115e)
- [x] Add macOS and Windows platform locale adapters with pure fallback-selection tests. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a3470ceaa9dc78c06c9c823, done: 2026-12-07T23:44:41.024235624-05:00, commit: 211ce42)
- [ ] Translate the annotate error family under the bilingual-error rule. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a39798a920341006e6e452f)
- [ ] Verify the TUI on a native Windows console, including mouse delivery and terminal restoration. (context: docs/plan_context/tui.md, id: 01a253b0d3e877938bc5fb1d7e9dc4df, blocker: native Windows console needed)
- [x] Write empty annotations without trailing whitespace. (commit: a31893d, impact: 5, exposure: 5, upfront: 1, carrying: 1, id: 01a293cede8d795c869e38e7282d295a, done: 2026-12-20T09:15:38.503048399-05:00)
- [x] List and purge orphaned annotation tombstones, retaining live ones. (commit: 4eaa896, impact: 5, exposure: 5, upfront: 2, carrying: 1, id: 01a293cee1ff7d5ea84114fa91b7a49b, done: 2026-12-20T09:15:39.193576003-05:00)
- [x] Check legacy state, stable listings and traversal costs; correct the migration instructions. (impact: 5, exposure: 10, upfront: 2, carrying: 1, id: 01a293cee5477996804f2971fcdab27e, done: 2026-12-20T09:16:26.840659671-05:00, commit: 4e93a41)
- [x] Publish the interactive README with 48 native listings and verify desktop, narrow and fallback views on Pages. (impact: 5, exposure: 10, upfront: 5, carrying: 2, id: 01a293cee78e75d7b80a6b7040327755, commit: 99df76d, done: 2026-12-20T09:38:00.394261185-05:00)
- [x] Support help and session notes in the taller README demo; show distinct depths and git and build folder controls. (impact: 5, exposure: 10, upfront: 3, carrying: 2, id: 01a294573dd577ada642827b06d52834, done: 2026-12-20T11:51:03.065012988-05:00)
- [ ] Run the real dirtree parser and renderer in the Elm README demo and verify editing, controls, fallback and responsive layouts. (impact: 5, exposure: 10, upfront: 7, carrying: 3, id: 01a295ccde9b796698d1f5bb374ce5e5)
- [x] Store saved views as versioned PB JSON and migrate legacy .dirtree-state with a recoverable original. (impact: 10, exposure: 10, upfront: 6, carrying: 3, id: 01a295cd515f7ac2af818ef9d9789426, done: 2026-12-20T18:51:10.281185455-05:00)

## Deferred review

- [ ] Obtain native review for `yo`, `ig`, `ps`, and `km` locale prose. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a3f7eeab8dc9520a8d9746c)
- [ ] Repair the pre-existing Khmer catalog corruption. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a457ef4a290160387eefe5e)
- [x] Record how dirtree glob changes must be coordinated with fsearch. Dirtree owns the shared grammar; changes need deterministic tests in both projects. (context: docs/plan_context/i18n-followups.md, id: 01a249ce2a4d73df8b586c18ab5415a3, commit: f70fe9c, done: 2026-12-06T00:23:48.630633174-05:00)
- Establish historical traversal budgets once a shared profiling history location and approved baseline are available. Linux branch reads were 32/64/128/256 for 8/16/32/64 one-file branches at 349bdc2 (alphabetical simple output, getdents64 inside branches only). (impact: 5, exposure: 5, upfront: 5, carrying: 2, id: 01a293cf9a5170389292dfd88fb9fd0e)
