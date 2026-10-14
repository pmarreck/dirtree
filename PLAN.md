# dirtree plan

Open work only. Completed history is in `docs/PLAN_LOG.md`; background belongs
in `docs/plan_context/`.

## Active work

- [x] Isolate state-writer temporary files by process ID so concurrent writers cannot collide (done 2026-10-14 14:45 EDT; commit `f167a62`).
- [ ] Reproduce and fully fix annotation-loss/state-rewrite regression; add a direct regression test (context: `docs/plan_context/state-annotation-loss.md`).
- [ ] Add macOS and Windows platform locale adapters with pure fallback-selection tests (context: `docs/plan_context/i18n-followups.md`).
- [ ] Translate the annotate error family under the bilingual-error rule (context: `docs/plan_context/i18n-followups.md`).

## Deferred review

- [ ] Obtain native review for `yo`, `ig`, `ps`, and `km` locale prose (context: `docs/plan_context/i18n-followups.md`).
- [ ] Repair the pre-existing Khmer catalog corruption (context: `docs/plan_context/i18n-followups.md`).
- [ ] Coordinate dirtree's glob grammar changes with fsearch (context: `docs/plan_context/i18n-followups.md`).
