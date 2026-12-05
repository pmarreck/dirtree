# dirtree plan

Open work only. Completed history is in `docs/PLAN_LOG.md`; background belongs
in `docs/plan_context/`.

## Active work

- [x] Report inherited settings and rules that affect the rendered tree and explain how to override them locally. (id: 01a24779b0ee739da95dd713299067fa; done: 2026-12-05T14:09:00-05:00)
- [x] Introduce one persistent open/close/show/hide/depth/color command per invocation, with short path-rule aliases, both depth value spellings, temporary view flags, and guidance for retired persistence options. (id: 01a24779b0ef76398a118a343ed2eef8; done: 2026-12-05T14:09:00-05:00)
- [x] Isolate state-writer temporary files by process ID so concurrent writers cannot collide (done 2026-10-14 14:45 EDT; commit `f167a62`).
- [ ] Reproduce and fully fix annotation-loss/state-rewrite regression; add a direct regression test (context: `docs/plan_context/state-annotation-loss.md`).
- [ ] Add macOS and Windows platform locale adapters with pure fallback-selection tests (context: `docs/plan_context/i18n-followups.md`).
- [ ] Translate the annotate error family under the bilingual-error rule (context: `docs/plan_context/i18n-followups.md`).

## Deferred review

- [ ] Obtain native review for `yo`, `ig`, `ps`, and `km` locale prose (context: `docs/plan_context/i18n-followups.md`).
- [ ] Repair the pre-existing Khmer catalog corruption (context: `docs/plan_context/i18n-followups.md`).
- [ ] Coordinate dirtree's glob grammar changes with fsearch (context: `docs/plan_context/i18n-followups.md`).
