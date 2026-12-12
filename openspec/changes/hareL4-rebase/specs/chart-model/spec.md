## ADDED Requirements

### Requirement: hareL4 Well-Formedness Rules
Validation SHALL also reject what hareL4's `WellFormed` rejects beyond the rules of *Well-Formedness Validation*, so that every accepted chart has a well-formed translation there: a state or data identifier that is not an XML `NCName`, an empty event descriptor or `<raise event>`, an `<if>` without a branch, and a history state without its default transition.

#### Scenario: Invalid name rejected
- **WHEN** a state id starts with a digit or holds a space
- **THEN** validation fails with `InvalidName` naming it

#### Scenario: Empty event name rejected
- **WHEN** a transition has an empty event descriptor
- **THEN** validation fails with `EmptyEventName`

#### Scenario: If without a branch rejected
- **WHEN** an `<if>` has no branch
- **THEN** validation fails with `EmptyIf`

#### Scenario: History without default rejected
- **WHEN** a history state has no transition
- **THEN** validation fails with `HistoryDefaultMissing`

### Requirement: History Default Target Rule
A history state's default transition SHALL target only non-history states below the history's parent, and for a shallow history only siblings of it, as hareL4's `WellFormed` requires.

#### Scenario: History default target must be a sibling
- **WHEN** a shallow history state's default transition targets a history state, or a state that is not its sibling
- **THEN** validation fails with `IllegalHistoryTarget` naming the target

### Requirement: Foreign Extension Rule
An extension SHALL be in a foreign namespace (not empty, SCXML or hareL4's), with an `NCName` as local name and a value of XML characters, as hareL4's `WellFormed` requires.

#### Scenario: Non-foreign extension rejected
- **WHEN** an extension is in the SCXML namespace
- **THEN** validation fails with `IllegalExtension`
