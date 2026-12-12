## 1. Dependency

- [x] 1.1 Move `lean/vertep-lean` to `leanprover/lean4:v4.36.0` and check LeanRDF and LeanRDF SHACL on it
- [x] 1.2 `require hareL4` at a pinned commit; `lake build` and the axiom pins stay green

## 2. Bridge

- [x] 2.1 `VertepLean.Harel.Bridge`: translate charts to `Harel.Core.WFChart (Harel.Tape …)`, annotated `@tg: implements:: [[openspec:formal-model#hareL4 Bridge]]`
- [x] 2.2 Prove that Vertep's `WellFormed` implies hareL4's `WellFormed` of the translation
- [x] 2.3 Replay the Rust trace corpus through hareL4 with `harel-oracle`'s request translation; record disagreements in a baseline, and annotate the test `@tg: verifies:: [[openspec:formal-model#hareL4 Bridge#Corpus agrees through hareL4]]`
- [x] 2.4 Send each disagreement to hareL4 as a defect or an erratum

- [x] 2.5 Rust validator: add hareL4's extra rules (R8), with a migration note for stored charts
- [x] 2.6 Require the hareL4 release with `m6-rebase-support` (R5–R7); remove the generated differential's cancel and budget exclusions, and close the generated differential through hareL4

## 3. Consumers above the step

- [x] 3.1a `Oracle` and `Json` on hareL4's replay; the oracle no longer imports `Step`
- [x] 3.1b `Theorems` and `Certify` on hareL4's `Interp` and `Spec` (`Harel/Theorems.lean`; the old `Theorems` stays until 3.2 and 3.3 stop using it, and goes in stage 5)
- [x] 3.2 `Config`: nothing in it was vertep-specific, so it is deleted; `Harel/Legal.lean` restates the theorem from hareL4's `Spec.start_legal` and `Spec.macrostep_legal`
- [ ] 3.3 `TypedStep` on `Harel.Core.Invariant`; fill `TypedStepSoundness`
  - [x] 3.3a the typing invariant of a macrostep (`Harel/Typed.lean`): typed tape, queue and effects; every `Preserves` obligation proved from `ChartTy` (`preserves_typing`), and `typed_macrostep`
  - [x] 3.3b `ChartTy` from the chart checker's facts over `Vertep.Chart` (`Harel/TypedChart.lean`: `ChartOkV`, `chartTy_of_okV`, `typed_macrostep_of_okV`); the platform events' typing (`Plat`) and the empty root id's `done.state.` stay assumptions of `ChartOkV`
  - [ ] 3.3c a start-up version (hareL4 has no `start_preserves`; it needs a small addition and release), then the typed requests and datamodel, and `TypedStepSoundness` itself

## 4. RDF

- [ ] 4.1 Projection and reconstruction over `Harel.Core.Chart`
- [ ] 4.2 Round trip and canonical-form theorems; SHACL shapes equivalence

## 5. Deletion and docs

- [ ] 5.1 Delete `VertepLean.IR`, `WellFormed`, `Step`, `Select`, and `Compiled` and `Tape` where superseded; annotate `@tg: implements:: [[openspec:formal-model#IR Model In Lean]]`
- [ ] 5.2 Restate *Executable Step Semantics*, *Step Determinism Theorem*, *Transition Selection Theorem* and *RDF Round Trip Theorem* over hareL4
- [ ] 5.3 Record R1–R4 in `tg.md` as Decision sections with typed edges; update the formal-model capability section
- [ ] 5.4 Run `tg check`, `tg ontology check` and `tg trace formal-model --gaps`, and close every gap
