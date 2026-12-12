## Context

hareL4 and vertep-lean model the same SCXML semantics with different IRs. hareL4's `Chart D` is generic over a `Datamodel`, keeps foreign extensions, and is compiled to `Fin n` tables in `WFChart`. vertep-lean's `Chart` mirrors the Rust IR, with `Expr := String`. Its `step` consumes a tape of Rust's own datamodel requests (`InitSession`, `AssignExpr`, …). hareL4's Tape datamodel records hareL4's requests, and `harel-oracle` translates Rust's requests into them.

## Goals / Non-Goals

**Goals:**
- vertep-lean imports the chart IR, WellFormed, step and selection from hareL4, and every vertep-lean theorem still holds, restated where its subject moved.
- Behaviour is unchanged: the Rust trace corpus replays the same through hareL4 as through vertep-lean today, apart from recorded errata.

**Non-Goals:**
- Changing the Rust core, the journal format or the semantics charts run under.
- Moving the agent, custody, journal, lease, wallet or protocol models; they do not depend on the chart core.

## Decisions

### R1. Stage behind a bridge, then delete

Translate Vertep charts to hareL4 charts first, and prove that well-formedness carries over. Consumers can then move one at a time, against a stable target, while the old step still runs beside the new one as a check.

Rejected: rewriting every consumer against hareL4 in one change. About 27k lines would move at once, and nothing would check the move while it happens.

### R2. The Rust differential runs through hareL4's request translation

vertep-lean's step compares Rust's exact request sequence. hareL4 compares translated requests (*Tape speaks hareL4's requests and the oracle translates*, in hareL4's decisions). After the rebase, the Rust oracle uses `harel-oracle`'s translation, and exact request order is checked on the translated requests.

Rejected: adding Rust's request vocabulary to hareL4's Tape. It would make the general library depend on one engine's protocol.

### R3. Fixed variant for vertep

The bridge sets `Variant.appendixD`, or whichever variant the stage 2 differential shows vertep matches, and records it in the chart's identity (`harel:variant`). Journals then replay to the same states, as the constraint *vertep journals must replay* requires.

### R4. Config shrinks rather than moves

`VertepLean.Config` (7.3k lines) proves that vertep's compiled tables agree with its tree. hareL4's `WFChart` tables come with the same proofs (`Harel.Core.Compiled`), so stage 3 keeps only what is vertep-specific in `Config` and deletes the rest.

### R5. hareL4 evaluates a failing `<invoke>` like vertep

hareL4 evaluates every attribute and param of an `<invoke>` before raising one `error.execution`, as the Rust core does (hareL4 decision *Invoke evaluates every attribute before failing*).

### R6. The microstep budget moves into hareL4

hareL4's traced interpreter gains a budgeted mode that returns the partial macrostep, proven to agree with the fuel interpreter below the budget (hareL4 *Budgeted traced macrostep*).

### R7. Session cancellation moves into hareL4

hareL4's core gains a `cancel` operation with a specification rule (hareL4 *Session cancellation in the core*).

### R8. vertep validates with hareL4's rules

The Rust validator adds hareL4's extra well-formedness rules: XML names for ids, non-empty event names, exactly one history default, foreign well-formed extensions. Task 2.2 is then an unconditional theorem. Stored charts that break the new rules get a migration note.

**Done (task 2.5).** `validate` reports `InvalidName`, `EmptyEventName`, `HistoryDefaultMissing` and `IllegalExtension`. The generator in `vertep-testkit` always gives a history its default. Two pieces wait for later stages: vertep-lean's own `WellFormed` and the RDF shapes still lack the four rules (changing them reaches the RDF equivalence proof of stage 4, and stage 5 deletes `WellFormed`), so the Rust-vs-Lean validation and shapes comparisons accept Rust rejecting on exactly these rules. `IllegalExtension` checks the namespace, the local name and the XML characters of the value; it does not parse an element extension's XML. The migration note is in `CHANGELOG.md`.

**Added while scoping task 2.2.** hareL4's `HistoryDefaultOk` also requires a default target to be a non-history state, a sibling of a shallow history, and below the parent for a deep one; vertep only required it below the parent. `IllegalHistoryTarget` now checks all three. A history default can no longer lead to a history state, so `HistoryDefaultCycle` can no longer fire; it stays as a guard. The kernel test of a default through a second history state was removed, since no accepted chart reaches that case. **Done (task 2.2).** `Vertep.Chart.toHarel_wellFormed` proves hareL4's `WellFormed` of the translation from Vertep's `WellFormed` and the structure `R8` (`VertepLean/Harel/WfState.lean`), and `toWFChart_ok` that the bridge then accepts the chart; the files `WfTree`, `Wf`, `WfExec`, `WfState` and `WfMain` carry the proof (positions and ancestors of the preorder, legal target sets, executable content, one state, the chart). The proof found two more gaps in R8, both now Rust rules: a history default's targets (above) and an `<if>` without a branch (`EmptyIf`). `R8` includes `ExtOk` of every extension, hareL4's `Extension.wf` of the translated extension. Rust checks that for an attribute extension and for the namespace, the local name and the characters of an element extension; it does not parse an element extension's XML, so a chart whose element extension does not parse, or whose root element is in the SCXML namespace, satisfies the Rust rules but not `R8`, and the bridge refuses it. `VT_BRIDGE_STRICT=1` makes the differentials report a chart the bridge refuses instead of skipping it, to find rules still missing.

### R9. Inline markup is written again by hareL4 (erratum)

vertep passes an `<invoke>`'s inline markup on as written; hareL4 keeps parsed fragments and writes them again, so `&gt;` in an attribute comes back as `>` and a prefix as a default namespace. Both are the same XML. This is recorded as an erratum, not changed in hareL4: the generated differentials replace inline invoke markup with plain text (`without_host_src`). A lone text body is passed on raw by both (hareL4 0.1.3 and 0.1.4).

### F1. hareL4 is slow on some generated charts (finding)

One generated chart made the replay through hareL4 run past 90 s while Rust ended at once. The stored shrunk case was a nested `<parallel>` chart, and shrinking then drifted into a chart the bridge refuses, so the original was not kept. The differentials through hareL4 skip such a case and count it as skipped. It is a speed limit of the reference interpreter, not a disagreement; a reproducing chart is still to be found.

## Risks / Trade-offs

- **[RDF round trip]** The proofs follow the shape of vertep's IR. Re-stating them over hareL4's IR, which keeps extensions and has `Initial.elem`, `LitOrExpr` and `IdSpec`, is the largest stage. Mitigation: project hareL4's IR into vertep's RDF vocabulary through the bridge first, then move the proofs.
- **[Toolchain]** LeanRDF must build on hareL4's toolchain. Mitigation: stage 1 does nothing else, so a LeanRDF fix can land on its own.
- **[Remaining differences]** 49 documents of the recorded IRP suite do not yet agree in hareL4's baseline (32 that vertep rejects, and 17 that needed hareL4's M3). Stage 2 re-runs them before any consumer moves.

## Findings (2026-12-10)

Stage 1 is done: vertep-lean builds on Lean 4.36.0 with `require hareL4`, and `scripts/check.sh` passes (no `sorry`, three axioms). Two proofs needed 4.36 changes: `WellFormed`'s decision procedure gets an explicit instance for `∀ a, o = some a → P a`, and one `grind` call in `Rdf/Equiv/StateRules` takes `splits := 40`.

Stage 2 so far: `VertepLean.Harel.Bridge` translates charts, and `vertep-oracle` replays a run through hareL4.

- **IRP suite:** 374 variants agree through hareL4, and the 12 that do not are listed in `crates/vertep-conformance/harel-baseline.tsv` (host-loaded `<invoke src>`, and `error.communication` raised by vertep's step). `differential_irp_suite_on_lean` requires exactly that list. Since hareL4 0.1.6 all 386 variants agree and the list is empty.
- **Bridge choices the differential forced:** content bodies go to the Tape verbatim, because hareL4 re-renders markup (trimmed, with `>` unescaped). An `<invoke>`'s inline document is markup, a text body as one text node. A `<script>` without a body is left out, and the vertep oracle restores `originverified` on forwarded events.
- **hareL4 defect fixed:** under late binding, hareL4 issued a second `declare` for a `<data>` item with no value. Fixed in hareL4 `78d2c9f`, which vertep now pins.
- **Outside the hareL4 comparison, for now:** runs that exhaust the microstep budget (hareL4's interpreter has fuel, not a budget with a partial macrostep), inputs after a session `Cancel` (hareL4 has no session cancellation), and documents vertep's host loads (`<data src>`, `<script src>`, `<invoke src>`; the generated differential strips them). Charts the bridge refuses are skipped: hareL4's `WellFormed` is stricter, requiring for example exactly one default transition on a `<history>`. Task 2.2 must state those extra rules.
- **Open, for task 2.4:** when an `<invoke>`'s `typeexpr` fails, Rust still evaluates its params before raising `error.execution`, while hareL4 stops at the first failure. This is the first generated counterexample still standing. hareL4 has to either evaluate like vertep or record an erratum.

### Done (task 3.1, oracle part)

`vertep-oracle` has one path: the chart is decoded from RDF, bridged, and replayed by hareL4's `replayRecords`. Its own replay, trace and record JSON are deleted, `VertepLean.Json` keeps only the value helpers `Types.Oracle` reads, and neither imports `Step`. `VT_LEAN_VIA_HAREL` and `--via-harel` are gone, so the harness always compares Rust with hareL4: the timeout is 90 s, generated charts drop host-loaded `<invoke src>`, and the IRP run is held to `harel-baseline.tsv`. `Theorems` and `Certify` still use vertep's `Step`; they are the rest of 3.1.

### Done (task 3.1b)

`VertepLean/Harel/Theorems.lean` restates step and start determinism, transition selection (enabled, conflict-free, optimal) and declared `<data>` requests on the translated chart, each as hareL4's theorem under `c.toWFChart = .ok w`. `Certify` lists these names in its certificates and no longer imports `Theorems`. The old `Theorems` stays because `Config` and `TypedStep` still use it; stage 5 deletes it. Known gap: `Certify` decides vertep's `WellFormed`, which lacks the R8 rules, so a certificate does not yet imply `toWFChart_ok`; stage 4 adds them to `WellFormed`.

### Done (task 3.2)

`VertepLean/Config` (7.3k lines, 23 files) is deleted. `VertepLean/Harel/Legal.lean` proves `configuration_wellformedness`, `compound_exclusivity` and `parallel_completeness` for the snapshots reachable by a start and macrosteps of the translated chart (`Reach`), from hareL4's `Spec.start_legal` and `Spec.macrostep_legal`. Cancelling is not in `Reach`: a cancelled snapshot is finished and has no configuration to be legal. The tree lemmas that `Rdf/Equiv` used (`state_inj`, `parentOf_eq`, `pos`, `pigeonhole` and the rest, about 400 lines) moved to `Rdf/Equiv/TreeFacts.lean`; stage 4 can replace them with the `WfTree` lemmas. The new `Compound exclusivity` and `Parallel completeness` tests are over the translated chart's `Fin` states.

