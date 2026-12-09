## Why

vertep-lean carries its own chart IR, `WellFormed` with its decider, step semantics and transition selection (`VertepLean.IR`, `WellFormed`, `Step`, `Select`). The IR mirrors the Rust IR field for field, and `Expr` is `String`. hareL4 (github.com/Volland/hareL4) was built as the general, proven foundation those modules should come from. It provides:

- a chart IR generic over its datamodel;
- `WellFormed` with a proven decider;
- a relational SCXML specification with a verified interpreter, errata as variants, and a factored selection policy;
- a proven SCXML round trip;
- the Tape datamodel, with a differential oracle that already agrees with vertep's Rust core on 356 of 405 recorded IRP documents;
- a typed Native datamodel whose `macrostep_sound_interp` has the shape of vertep-lean's `TypedStepSoundness` hook.

hareL4's milestone M6 ends when vertep-lean's IR, WellFormed, Step and Select modules are deleted and replaced by imports of hareL4. About 27k lines of vertep-lean depend on those four modules:

| Part | Lines |
| --- | --- |
| Rdf: projection, reconstruction, round trip, equivalence | 13.3k |
| Config | 7.3k |
| Types | 3.9k |
| TypedStep | 1.7k |
| Certify, Oracle, Json, Theorems and Compiled | 1.2k |

The agent, custody, journal, lease, wallet and protocol models (8.8k lines) do not depend on them and stay as they are. The move is too large for one step, so this change stages it.

## What Changes

The work is in five stages. Each one leaves `lake build`, the differential oracle and the axiom pins green.

1. **Dependency.** Move vertep-lean to hareL4's Lean toolchain (v4.36.0), check that LeanRDF builds on it, and require hareL4 at a pinned commit. Nothing else changes.
2. **Bridge.** Add `VertepLean.Harel.Bridge`, which translates every well-formed Vertep chart to `Harel.Core.WFChart (Harel.Tape …)` under `Variant.appendixD`. Prove that Vertep's `WellFormed` implies hareL4's `WellFormed` of the translation. Run the Rust trace corpus through hareL4 as well as through vertep-lean's own step, and record every disagreement as hareL4's `harel-oracle` baseline does.
3. **Consumers above the step.** Move `Theorems`, `Certify`, `Oracle`, `Json`, `Config` and `TypedStep` to hareL4's `Interp`, `Spec` and `WFChart` tables. hareL4's `Compiled` tables and `Legal`, `Select` and `Sound` theorems take the place of most of `Config`. The `TypedStepSoundness` hook is filled from hareL4's `Harel.Core.Invariant` framework.
4. **RDF on hareL4's IR.** Re-state the RDF projection, reconstruction, round trip and SHACL shapes over `Harel.Core.Chart`. This is the largest stage.
5. **Deletion.** Delete `VertepLean.IR`, `WellFormed`, `Step`, `Select`, and `Compiled` and `Tape` where hareL4 supersedes them. Update the formal-model requirements.

Out of scope: changing the Rust core or the semantics vertep's charts run under. vertep journals must replay to the same states (hareL4 constraint *vertep journals must replay*). The bridge therefore fixes the variant to the one vertep runs today, and every remaining difference is either fixed in hareL4 as a defect or recorded as an erratum in hareL4.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `formal-model`:
  - *IR Model In Lean* takes the IR, `WellFormed` and its decider from hareL4.
  - *hareL4 Bridge* is added for stages 2 to 4.
  - *Executable Step Semantics*, *Step Determinism Theorem*, *Transition Selection Theorem* and *RDF Round Trip Theorem* are restated over hareL4 in stage 5.

## Impact

- `lean/vertep-lean`: the lakefile, the toolchain, and every module that imports `VertepLean.IR`, `WellFormed`, `Step` or `Select`.
- CI: the Lean job builds hareL4 as a dependency, and the differential oracle gains the hareL4 replay.
- hareL4: differences the bridge finds become hareL4 defects or errata, under hareL4's own review.
- Requirements: [[openspec:formal-model#IR Model In Lean]] (modified) and [[openspec:formal-model#hareL4 Bridge]] (added).
