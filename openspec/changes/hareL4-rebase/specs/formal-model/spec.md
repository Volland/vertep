## MODIFIED Requirements

### Requirement: IR Model In Lean
The Lean package SHALL take the chart IR, the `WellFormed` predicate and its decision procedure proven correct from hareL4 (`Harel.Core`), pinned as a Lake dependency, and SHALL NOT define its own. The chart model's well-formedness rules SHALL be equivalent to hareL4's `WellFormed` on the charts the bridge translates.

#### Scenario: Decision procedure correct
- **WHEN** the decision procedure for `WellFormed` is applied to a chart
- **THEN** a theorem states it returns true exactly when `WellFormed` holds

#### Scenario: Same verdict as Rust validation
- **WHEN** generated charts are validated by the Rust core and by the Lean decision procedure
- **THEN** the verdicts are equal for every chart

#### Scenario: No IR of its own
- **WHEN** the package is inspected
- **THEN** it has no `VertepLean.IR`, `VertepLean.WellFormed`, `VertepLean.Step` or `VertepLean.Select` module, and it imports them from hareL4

## ADDED Requirements

### Requirement: hareL4 Bridge
The Lean package SHALL translate every well-formed Vertep chart to a hareL4 `WFChart` over the Tape datamodel, under the variant vertep's charts run under, and SHALL prove that the translation of a well-formed chart is well formed. The differential oracle SHALL replay the Rust trace corpus through hareL4, with every disagreement listed in a baseline with its reason.

#### Scenario: Well-formedness carried over
- **WHEN** a chart satisfies Vertep's `WellFormed` and the rules hareL4 adds (`R8`: XML names, non-empty event names, foreign well-formed extensions, a non-empty `<if>`, one history default with non-history targets)
- **THEN** a theorem gives hareL4's `WellFormed` of its translation, so `toWFChart` accepts it

#### Scenario: Corpus agrees through hareL4
- **WHEN** the Rust trace corpus is replayed through the bridge
- **THEN** every chart outside the baseline gives the same configurations and effects as the Rust core
