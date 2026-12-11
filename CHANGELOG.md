# Changelog

All notable changes to Vertep are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Vertep uses
[Semantic Versioning](https://semver.org/); before 1.0, a minor version may break APIs.

All crates of the workspace and both npm packages share one version.

## [Unreleased]

### Changed

- **Breaking, stricter validation** (change `hareL4-rebase`, R8). `validate` adopts the
  well-formedness rules of hareL4, the Lean statechart library vertep-lean is moving onto, so a
  chart that `validate` accepts also has a well-formed translation there. Five rules are new
  and one is tighter, with these violations:
  - `InvalidName`: a state or data id that is not an XML `NCName`: it must start with a letter
    or `_`, and continue with letters, digits, `_`, `-` and `.`; no `:` or spaces.
  - `EmptyEventName`: an empty event descriptor on a transition, or an empty `<raise event>`.
  - `HistoryDefaultMissing`: a `<history>` without its default transition. Before, it entered
    its parent's `initial`.
  - `EmptyIf`: an `<if>` without a branch.
  - `IllegalHistoryTarget` is stricter: a history default target must be a non-history state
    under the history's parent, and for a shallow history one of its siblings.
  - `IllegalExtension`: an extension in the empty, SCXML or `https://w3id.org/harel#` namespace,
    with a local name that is not an `NCName`, or a value with characters XML does not allow.

  **Migrating stored charts.** Run `validate` over stored charts and fix what it reports: rename
  ids (for example `1st` to `s1`, `a b` to `a_b`), give each `<history>` a default
  `<transition target="...">` to the state it used to default to (the parent's first child, or its
  `initial`), point each shallow history's default at a sibling, drop empty event descriptors and `<if>` elements without a branch, and move extensions to your own namespace. A stored
  chart that breaks one of these rules is refused at load, like any other violation, until it is
  fixed.

## [0.1.14] - 2026-11-17

Mailbox backends chosen per address, the forged-support refusal for rules, and specifications for
M18 (runtime performance), M19 (custody proof) and M20 (portable rules). M13 is archived.

### Added

- **Mailbox backends per address.** `RoutedMailboxes` picks a mailbox backend per address (scheme,
  prefix or exact match; first rule wins), with `MailboxBackend` = `Memory`, `Store(Storage)`
  (tiramemsu directory via `MailboxBackend::tiramemsu`, or any `Storage`) or `Custom(factory)`
  such as a relay inbox over a remote TSP mediator. `MailboxConfig` is the same thing as JSON;
  `NodeBuilder::mailbox_config` applies it and `vt mailbox check FILE` validates one offline.
  `mailbox::TIRAMEMSU_SUPPORT` says whether a build can open tiramemsu mailboxes. The OpenSpec
  change `mailbox-backends` is archived into `messaging`.
- Rules: a conclusion whose support names a statement its run never read is refused with
  reason `forged-support` (`RulesError::ForgedSupport`); the last open `rule-decider` scenario
  is verified.
- OpenSpec change `m20-portable-rules`: a pure-Rust engine for the portable part of the rules
  profile, so rule decisions run in the browser, on Windows and in Python (specified, not built).
- OpenSpec change `m18-runtime-performance` (benchmarks with a CI regression gate, faster
  receives, bounded mailboxes; it takes over the M13 benchmark suite) and a finer
  `m19-custody-proof` (specified, not built).
- Article: *Build it as a chart*, building with Vertep compared with XState, Akka and Orleans.

### Changed

- M13 (production readiness) is archived.
- Supply chain: the chrono "unmaintained" notice (RUSTSEC-2026-0543, no vulnerability) is a
  recorded `cargo-deny` exception; `didwebvh-rs` 0.8, which `vertep-webvh` wraps, requires chrono.
- The release workflow downloads the npm and SBOM artifacts by name.

## [0.1.13] - 2026-11-17

Milestones M10 (agent protocols) and M12 (decision records) archived, M13 (production readiness)
nearly done, and a custody safety fix. M7 and M11 archived; the M7 custody proof moves to
`m19-custody-proof`.

### Added

- **Journal shipping** (`vertep-cluster`, M13): a pull protocol over the cluster transport. A
  follower pulls entries after its durable head; the leader answers in order with SHA-256
  digests under its fencing token (`ShipLeader`, `ShipFollower`, `QuicShipLink`). Resumes after a
  dropped link or a restart, bounds memory by a byte window, and its fault histories replay
  through the Lean lease model. `JournalStore::read_range` and `Entry::digest` in `vertep-store`.
- **WebSocket live delivery** (`vertep-federation`, feature `ws`): `WsLiveNetwork`,
  `WsLiveServer` and `PickupLoop` deliver relay mailbox messages over a socket with the same
  envelope and acknowledgement, falling back to polling when the socket is refused or drops.
- **Bundle verification in the bindings** (M12): `verifyBundle` and `counterfactualBundle` in
  `@vertep/web` (journal build) and `vertep.verify_bundle`, `vertep.counterfactual_bundle` in
  Python; error `BundleInvalid`.
- **Dispositions in Lean** (M12): 14 disposition vectors replay strictly through
  `vertep-decide --strict`; `VertepLean/Disposition.lean` proves an accepted answer was offered.
- The M12 decision-records View, and M12 archived (12 requirements in `openspec/specs/`).

- **Kolyada spaces on the wire** (`vertep-federation`, M10): `JoinPolicy` (refuses by default),
  `SpaceTransport::fan_out` (one sealed copy per recipient over the relays), `SpaceMember`.
- **Chart role binding** (M10): `vt:plays` on `<scxml>`; the inbox checks protocol messages where
  grants run and the outbox checks sends; `RoleBinding`, `Federation::bind_roles`.
- **`vt kolyada`**: `validate`, `hash`, `project`, `offer`, `check`, `vectors`.
- **Lean protocol model** (M10): `Protocol*.lean` and the `vertep-kolyada` checker, with recorded
  Rust histories replayed strictly in CI. M10 archived.
- **Docs audit** (M13): `scripts/docs-audit.py` checks availability claims on the site and roadmap
  against the code in CI and before each release.
- **Custody model** (M7): `CustodyJointStale.lean` refutes the joint-consensus conjectures as first
  stated; corrected statements (`OneWriterPerEpochR`, `CommittedSurvivesR`) are checked by search
  and strict replay, not yet proven. The custody oracle now rejects stale-record elections.

### Changed

- The Kolyada payload checker counts distinct values and accepts only scalars in `in` lists, to
  agree with SHACL.

### Fixed

- **Custody elections** (`vertep-objects`): after four prepare rounds `CustodyHost::elect` could
  elect under a configuration record a promise had superseded, which can give an epoch two
  writers. It now fails with `NoQuorum` and `activate` retries above the highest epoch seen.
- The DIDComm relay tests are now compiled and run in CI (the `didcomm` feature was never on).

## [0.1.12] - 2026-11-16

Version 0.1.12 was merged but never published to crates.io, PyPI or npm; its changes ship in
0.1.13.

Milestone M12 (decision records): redaction completed. Milestone M13 (production readiness):
tiers, docs audit, toolchain, supply chain and the ten-minute path.

### Added

- **Recorded outcomes** (`vertep-agent`): a journal entry carries an optional `outcome` (the
  answers of the conditions evaluated, the transitions taken, the configuration after). The host
  now applies an input, appends it with its outcome, then performs the effects. After an erased
  value, replay follows the recorded outcome instead of re-evaluating, so a fresh host reaches
  the state the actor was really in; `AgentHost::replay_report` and `AgentMachine::apply_following`.
  `replay: recorded` now appears only when a condition could have read an erased value.
- **Sensitive-field marks** (type language): `@sensitive`, `@subject` and `@retain(P30D)` on
  record fields, projected to JSON Schema (`x-vt-sensitive`, `x-vt-subject`, `x-vt-retention`)
  and SHACL (`vt:sensitive`, `vt:dataSubject`, `vt:retention`); `SealPolicy::from_chart`.
- **Erasure retracts derived facts** (`vertep-rules`): `retract_erased` and `RetractOnErasure`
  (an `ErasureHook` for `SealingJournal`) retract the subject's statements and every rule-derived
  fact resting on them in one recorded transaction; the erasure entry lists the derived facts.
- **Stability tiers** (M13): every crate and package declares `stable`, `preview` or
  `experimental` in its manifest; `site/tools/tiers.py` renders the README and
  `site/docs/tiers.html` tables, and CI fails on a missing tier or a stale table.
- **Reproducible build** (M13): `scripts/build.sh [--container]` builds `@vertep/web`,
  `@vertep/dm-ecma` and the Python wheel from a clean checkout and smoke-tests each, with every
  tool version pinned in `scripts/toolchain.env` and the image in `.devcontainer/Dockerfile`;
  on macOS it works around Homebrew LLVM's missing `libz3` by itself. `CONTRIBUTING.md` documents it.
- **Supply chain** (M13): `deny.toml` (advisories, licences, bans, sources) enforced in CI with
  three recorded advisory exceptions; a release workflow that writes CycloneDX SBOMs, builds the
  npm tarballs in the pinned image, attests tarballs, SBOMs, wheels and the sdist with signed
  GitHub build provenance, verifies the attestations and attaches everything to the release.
- **Ten-minute path** (M13): `scripts/ten-minute-path.py` runs the site's quick start and the
  credit-decision page as written and fails, naming the step, when a command fails or prints
  something other than the page shows; CI runs it on a clean runner.

### Fixed

- A docs audit of the site, README and roadmap against the code fixed about 80 stale or wrong
  statements (agent journal, redaction, Python on PyPI, npm tags, `vt` commands, Kolyada, Lean
  counts); the `vt --help` output and the credit-decision page now show what the code prints.

## [0.1.11] - 2026-11-16

Milestone M12 (decision records), the rest of the first part: bundles, signed journals,
counterfactual replay and redaction.

### Added

- **`vertep-agent`**: `Bundle` and `AgentHost::export_bundle`: a journal, the chart versions it ran
  under (canonical N-Quads keyed by version hash) and a manifest of SHA-256 digests;
  `Bundle::verify` recomputes every explanation offline with no decider call. `EntrySealer`
  hook and `StoreAgentJournal::with_sealer`. `AgentHost::counterfactual` replays a journal under
  another chart version into scratch machines and reports where decisions diverge.
- **`vertep-objects`**: `ChainedAgentSealer` gives an agent journal the durable-object hash chain
  and signatures; `verify_agent_journal`.
- **`vertep-cli`**: `vt explain BUNDLE [--position N] [--json]` and `vt verify-bundle`.
- **Redaction** (`vertep-agent::redaction`): `SealingJournal` seals the fields a `SealPolicy` marks
  sensitive under per-subject ChaCha20-Poly1305 keys behind a `KeyStore`; `erase` destroys the key
  and appends an `erasure` entry (the chain and signatures still verify); `expire` erases
  subjects past their retention horizon. `Explanation.replay` is `recorded` once an erased value
  is in the journal.

### Not yet

- The `sensitive` marker in the type language, replay that follows recorded transitions after an
  erasure (a guard reading an erased value is re-evaluated and may diverge), retraction of
  rule-derived facts on erasure, and the snapshot policy.

## [0.1.10] - 2026-11-15

Milestone M12 (decision records), second slice: the explanation view.

### Added

- **`vertep-agent`**: `AgentHost::explain(actor, position)` returns an `Explanation` derived by
  replay from the journal and the registered chart versions, never stored: the state before and
  after, the states entered and exited, the effects of the entry, and for a decision the offer,
  the choice, the disposition, the decider, the transitions taken and the rationale as a claim
  labelled `unverified claim by the decider`. `Explanation::to_json` for tools. A host with no
  decider bound gives the same explanation as the host that ran the decision.

### Not yet

- The explanation bundle with `vt explain` and `vt verify-bundle`, chained agent journals,
  redaction and counterfactual replay of M12; exposure through `vertep-wasm` and `vertep-py`.

## [0.1.9] - 2026-11-15

Milestone M12 (decision records), first slice: the entry format. Change `m12-decision-records`.

### Added

- **`vertep-agent`**: every decision and refusal entry of an agent journal carries a
  `disposition` (`accepted`, `refused-not-offered`, `refused-guard`, `refused-invalid`, `stale`,
  `fallback-on-deadline`, `fallback-on-refusal` (reserved), `refused-by-decider`) and the `offered`
  events, set by the host from `AgentMachine::disposition_of` before it journals the input.
  Entries written by earlier versions open and read as `unknown`
  (`JournalEntry::disposition_or_unknown`).

### Changed

- `JournalEntry` has two new public fields; code that builds one with a struct literal needs
  `disposition: None, offered: None` (before 1.0 a minor version may break APIs).

### Not yet

- The explanation view, bundles, chained agent journals, redaction and counterfactual replay of
  M12, and strict replay of dispositions through the Lean oracle.

## [0.1.8] - 2026-11-15

Milestones M15 to M17 finished and archived (changes `m15-rule-invariants`, `m16-verified-rules`, `m17-agent-rules`); design in `tg.md/views/rules.md`.

### Added

- **`vertep-rules` (M15)**: derived facts are members of the graph `<subject>/derived` (not the
  state graph); the example `invariant`.
- **`vertep-rules` (M16)**: `check_profile` and `Derivation.profile_checked`;
  `RuleBundle::unnecessary_support`; `totality` (sampled over the contexts given); an
  ELPI-versus-Datalog vector; `lean_certificate` and `check_certificate`: Lean certificates for
  clauses made of `tm.triple` atoms and integer comparisons, checked by the Lean kernel against the
  new `VertepLean.RuleCert` (soundness and completeness proved, axioms pinned). Anything outside
  the fragment is reported, and the clause parser and the store membership of statements are
  trusted.
- **`vertep-rules` (M17)**: the `authoring` module (an ordered gate with structured errors, inert
  proposals with authorship, shadow runs with sampling, staged journaled promotion, a refusal of
  self-governance, clause diff), the agent tool `vt:tool/rules/propose`, and
  `RuleDecider::with_scope` for scoped-live programs.
- **`vt rules`**: `propose`, `shadow`, `promote`, `profile`, `unnecessary`, `certify`.
- Docs page `site/docs/rules.html`.

### Not yet

- The derivation as a field of the decision entry, the whole-bundle `vt verify-bundle` and
  retraction of derived facts on erasure belong to M12 (decision records).

## [0.1.7] - 2026-11-15

Milestones M14 (rules decider) and M15 (rule invariants, most of it). Changes `m14-rules-decider` (archived) and `m15-rule-invariants`; design in `tg.md/views/rules.md`.

### Added

- **`vertep-rules`** (new crate, first published in this release): rule programs stored in the
  shard's tiramemsu file and run by lean-elpi through tiramemsu. A `RuleDecider` answers with the
  event its conclusion names and the statements that conclusion rests on as its rationale (a
  derivation, not a claim); `Derivation` pins the program closure by digest, the engine and the
  fuel; `verify` replays a decision against the rules of its day; `RuleBundle` re-runs a decision
  offline in a fresh store; `counterfactual` tries another program version on recorded decisions
  and writes nothing; `enforce` turns commit-time enforcement on (checking existing data first);
  `materialize` writes derived facts with their support. Everything that needs the engine is
  behind the `native` feature, off by default: without it constructors return
  `RulesError::Unavailable` and nothing native is linked. The native library `libleanelpi` is
  about 154 MB and exists for darwin and linux on arm64 and x64.
- **`vt rules`** (feature `rules` of `vertep-cli`, off by default): `put`, `show`, `check`, `diff`,
  `enforce`, `unenforce`, `materialize`, `bundle`, `verify-bundle`, `counterfactual`.
- **`DeciderKind::Rules`** in `vertep-agent`.
- **`AppendError::Refused`** and **`Violation`** in `vertep-store`; `vertep-tiramemsu` maps an
  enforced program's violation to it. The runtime dead-letters a refused turn: nothing is written,
  the message is acknowledged and the actor steps down unchanged.
- Specs for M16 (verified rules) and M17 (agent rules), and the example
  `crates/vertep-rules/examples/credit.rs`.

### Changed

- `AppendError` and `DeciderKind` each gain a variant. Code that matches them exhaustively needs a
  new arm (before 1.0 a minor version may break APIs).

### Not yet

- The derivation is not yet a field of the decision entry and there is no whole-bundle
  `vt verify-bundle` (both wait on M12). Derived facts are written to the shard, not to a named
  graph per actor, and are not retracted on erasure.
- The npm packages and the Python package carry the new version but the rules decider is not part
  of them: the native library is not built for WebAssembly or Python.

## [0.1.6] - 2026-11-14

Milestones M10 (agent protocols, core) and M11 (Python bindings), plus the regulated-work documentation. Changes `m10-agent-protocols` (core) and `m11-python-bindings`; designs in `tg.md/views/kolyada.md` and `tg.md/views/python.md`.

Milestone M11: Python bindings. Change `m11-python-bindings`; design in `tg.md/views/python.md`.

### Added

- **`vertep-kolyada`** (new crate, first published in this release): verifiable role-based agent
  protocols, hash-identified JSON-LD choreographies that any peer can project, check and run, with
  signed envelopes, causal delivery and conformance vectors. The join policy, sealed fan-out, the
  mailbox binding, `vt kolyada` and the Lean model are not yet there.
- **`examples/credit-decision`**: a regulated lending decision with a model underwriter, a policy
  ceiling, a human officer and an audit from the journal alone; the site pages `why`, `regulated`
  and two articles on explainable decisions; drafts of `m12-decision-records` and
  `m13-production-readiness`.
- **`vertep-py`** (new crate, not published to crates.io) and the **`vertep` Python package**
  (`bindings/python`, for PyPI): the actor system's command bridge as a PyO3 extension and a
  plain-Python API on top.
  - `ActorSystem`, `Actor`, `Snapshot` and `Subscription`: charts from SCXML, YAML or RDF, virtual
    actors by type and key, events as a name plus keyword payload, one snapshot per changing
    macrostep, `journal`, `as_of`, `can`, SPARQL, and typed errors with the bridge's stable codes.
  - **Explicit time:** a system clock (`wait`) or a virtual clock (`advance`), so tests never sleep.
  - **Durable files:** `storage="file"` is a tiramemsu file the Rust runtime and `@vertep/web`
    open too; durable timers that fell due while closed fire once at start.
  - **Guards and actions in Python**, bound by IRI with the JavaScript contract; `dev=True`
    reports impure ones.
  - One `abi3` wheel per platform for CPython 3.9 and later, plus an sdist.
- Python examples in `examples/python`, each checked against its recorded output.
- Docs page `site/docs/python.html`; release workflow `python-release.yml` (wheels for five
  platforms, smoke tests, TestPyPI dry run, PyPI Trusted Publishing) and
  `bindings/python/RELEASING.md`; a `python` CI job.

||||||| parent of 8cb841a (Mailbox backends chosen per address, from code or a JSON file)
## [0.1.5] - 2026-11-14

Milestone M9: agent wallets. Change `m9-agent-wallet`; design in `tg.md/views/wallet.md`.

### Added

- **`vertep-wallet`** (new crate): a wallet per identity that receives, keeps, presents, issues
  and verifies verifiable credentials.
  - **Protocol-based:** every exchange is a journaled run of a role chart (issuer, holder,
    verifier) in an agent host; restarts and replays need no wallet-specific code, and the
    role charts are certified by `vt certify`.
  - **Pluggable:** exchange protocols, credential formats, credential stores, consent
    policies and status resolvers are traits in a `WalletRegistry`, registered by IRI.
  - **Consent** is a `vt:decide` state whose candidates the consent policy computes, so no
    decider (an LLM included) can disclose more than the policy allows.
  - **Sealed store:** credentials encrypted at rest under a content key only the key manager
    unwraps; the graph and the journal hold metadata and digests only.
  - **Formats:** VCDM 2.0 with Data Integrity `eddsa-jcs-2022` and `eddsa-rdfc-2022`
    (bundled JSON-LD contexts, W3C test vectors), and SD-JWT VC with EdDSA.
  - **Protocols:** the Vertep Credential Exchange over TSP (relationships, routed through a
    mediator); OpenID4VCI 1.0 with the pre-authorised code flow and OpenID4VP 1.0 with DCQL and
    `direct_post`, with axum endpoints and a `ureq` holder.
  - **Status:** W3C Bitstring Status List, local or over HTTP, failing closed.
  - **Conformance kit** (feature `testkit`): an adversarial network that records exchange
    histories for the Lean checker.
  - **Grant credentials** are wallet credentials: presented over any protocol, they become
    grants the federation enforces before the journal.
- **Lean:** the exchange model `Wallet` with six theorems proven over every interleaving and a
  network adversary (possession before issuance, one issuance per offer, consent before
  presentation, disclosure within consent, sound acceptance, one acceptance per nonce), a
  counterexample showing the audience check is necessary, and the checker `vertep-wallet`
  (proven sound) that replays exchange histories.
- **`vt wallet`:** `create`, `trust`, `allow`, `list`, `show`, `issue`, `offer`, `accept`,
  `request`, `present`, `verify`, `revoke` and `conformance`.
- **Facade:** feature `wallet`.

### Changed

- `vertep-federation`: Data Integrity signing and verification moved to
  `data_integrity` (any EdDSA cryptosuite's canonicalisation); grant credentials use it, with
  the same API.
- The `m9-agent-wallet` change is archived; its requirements are in `openspec/specs/agent-wallet`,
  `credential-exchange`, `oid4vc` and `did-identity`.

## [0.1.4] - 2026-11-13

Layout is formatting: charts drawn in the Vertepnyk designer keep their version. Change
`layout-namespace`.

### Added

- **Layout namespace** `https://w3id.org/vertep/layout#` (prefix `vl`), exported as
  `vertep_core::ir::VL_NS` and from `vertep-scxml`.
  - **SCXML:** the reader drops every `vl` attribute and element and lists it in
    `LossReport::formatting` as `LossKind::Layout`. Strict mode accepts it, and other foreign
    namespaces are unchanged.
  - **YAML:** an optional top-level `layout` key is accepted and ignored; the writer never
    emits it.
  - Layout never reaches the IR, so moving a box never changes the chart hash or version IRI.

### Fixed

- **`@vertep/web` in Electron workers:** the client and worker no longer mistake a Web Worker
  with Node integration (Obsidian, for one) for Node's `worker_threads`. Before, the worker
  waited on `node:worker_threads` and the client never got an answer.

### Changed

- The `m8-webvh` and `layout-namespace` changes are archived; their requirements are in
  `openspec/specs/webvh-identity`, `webvh-hosting`, `scxml-format` and `yaml-format`.
- CI tests the cluster shard hash on `macos-15-intel` in place of the retired `macos-13`
  runner.

## [0.1.3] - 2026-11-13

Milestone M8: `did:webvh` hosting. Change `m8-webvh`; design in
`tg.md/views/durable-objects.md`.

### Added

- **`vertep-webvh`** (new crate): `did:webvh` authoring and hosting.
  - **Authoring:** create, update, rotate with pre-rotation, and deactivate DID logs. Every
    signature goes through the `KeyManager` (`KmSigner`); no private key reaches a log, a file
    or the caller.
  - **Documents:** built from Vertep identities, with `TSPTransport`, `DIDCommMessaging` and
    `VertepCustody` services and the object controller's key.
  - **Verification before publishing:** errors name the first failing entry, or say how many
    witness proofs are missing.
  - **Custodians as witnesses** (feature `custody`):
    - an object's log names its custodians as witnesses at the custody quorum;
    - a custodian witnesses only valid next entries, signed by a current update key, that
      declare a custodian set it accepted;
    - custody changes carry their log entry, and the writer publishes it after the switch
      (`WebvhPublisher`).
  - **Publishers:** directory, git and command, writing the `did:webvh` 1.0 layout
    (`did.jsonl`, `did-witness.json`, `did.json`).
  - **Log server** (feature `server`): content types, CORS, a cache lifetime capped by `ttl`,
    GET and HEAD only, no path traversal.
  - **Fetchers:** `DirectoryFetcher` and `RoutedFetcher` map domains to directories or local
    servers.
- **`vt webvh`:** `create`, `update`, `rotate`, `deactivate`, `verify`, `witness`, `publish`,
  `serve`, `object create` and `custody change`.
- **`vt-mediator`:** `did = "webvh:<host>[:<path>]"` creates the mediator's own `did:webvh` on
  first start, keeps it across restarts and serves its log beside `/tsp`.
- **`vertep-objects`:**
  - a custody `witness` request and `witnessed` response (also in the custody ontology);
  - an `EntryWitness` policy for replicas (`Replica::set_witness`);
  - `WitnessSource`, implemented by `CustodyHost`;
  - `CustodyHost::set_publisher`;
  - `CustodyFixture::for_object` and `rebind` in the testkit.

### Changed

- **Breaking:** `DocumentPublisher::publish` takes a `&dyn WitnessSource`, through which the
  publisher collects the custodians' witness proofs.

### Known limitations

- **Interop:** the DIF test-suite vector `witness-update` lowers its own witness threshold and is
  refused, as `didwebvh-rs` refuses it. A witness change applies only after the entry that makes
  it.
- **Not supported:** moving a DID to another domain, and watchers.

## [0.1.2] - 2026-11-13

Milestone M7: durable objects. Change `m7-durable-objects`; design in
`tg.md/views/durable-objects.md`.

### Added

- **`vertep-objects`** (new crate): durable objects.
  - **Identity:** an object is a virtual actor with a `did:webvh` address that never changes,
    whichever host serves it.
  - **Verifiable journal:** every entry states its object, position, custody epoch, writer,
    the previous entry's hash, its own hash and the writer's signature, so anyone can verify a
    replica from genesis (`chain`).
  - **Decentralised custody:** the object's DID document names its custodians. *Hosts* may
    write the object; *keepers* store encrypted copies they cannot read.
  - **One writer per epoch:** a host writes only after a majority of custodians promised it a
    new epoch (Paxos over the whole log), with no coordinator, lease authority or clock.
  - **Commit before effects:** an entry commits once a quorum accepted it, and the runtime
    performs a turn's sends and timers only after commit.
  - **Moving and changing:** handoff, failover, equivocation evidence, and controller-signed
    custodian-set changes by joint consensus.
  - **Over TSP:** custody travels as TSP messages, directly or through a store-and-forward
    mediator (feature `tsp`).
  - **Runtime integration:** `ObjectStorage` and `serve_object` run objects in
    `vertep-runtime`, which needs no changes.
  - **Example:** `three_orgs` runs a support agent across three organisations and survives
    the loss of the first.
- **`vertep-tsp-mediator`** (new crate, `vt-mediator` binary): a TSP mailbox mediator. TSP 1.0
  defines no store-and-forward; this adds it.
  - A TSP 1.0 routed-mode intermediary with durable mailboxes per recipient VID on tiramemsu.
  - A versioned pickup protocol carried inside TSP (`register`, `status`, `deliver`,
    `received`, `unregister`) and live WebSocket sessions.
  - Quotas and retention, and a replicated deployment.
  - Prometheus metrics, a Docker image and a two-mediator compose file.
  - Interop with the `tsp_sdk` reference wallet.
- **`vertep-federation`:**
  - `tsp_mailbox`: the client of a TSP mediator mailbox, which acknowledges after the journal
    append.
  - `live`: live delivery over WebSocket for TSP and for DIDComm Pickup 3.0
    (`live-delivery-change`).
- **`vertep-agent`:** `StoreAgentJournal` keeps an agent's inputs in any `JournalStore`, so
  agents survive restarts and fork from storage. An agent journaled into a custody store is a
  durable object.
- **`vertep-cluster`:** `ReplicaLink` and `ship_suffix`, the suffix shipping of standby
  replication generalised over the batch type. Custody reuses them.
- **Lean (`vertep-lean`):**
  - Custody model `Custody`: one writer per epoch and committed-log survival are proven for a
    fixed custodian set.
  - `CustodyJoint`: custodian-set changes by joint consensus. Quorum intersection and safety
    for runs without a change are proven. Safety for runs that change the set is an open
    conjecture, checked by random search and by replay.
  - `CustodyReconfigUnsafe`: counterexamples to the first reconfiguration rule.
  - `vertep-custody`: replays the Rust fault histories in strict mode.
- **Repository:**
  - `CHANGELOG.md`.
  - The durable-objects docs page and architecture view.
  - Decisions, constraints and the M7 milestone in `tg.md`.

### Changed

- `AgentJournal` gains `try_read`, with a default that calls `read`. The agent host replays
  through it, so a failing store is a `HostError::Journal`, never an empty journal.
- The cluster's `ReplicatedJournal` ships through `ship_suffix`; its behaviour is unchanged.
- npm: `npm test` runs `packages/web/test/*.test.mjs`. Node 24 failed on the bare directory.
- CI: the browser tests start headless Chrome without its sandbox on runners, and clean up when
  Chrome fails to start. The WebAssembly job has a 45-minute limit.

### Fixed

- **Custody (found before release):**
  - A deposed writer could count its own replica toward a quorum it had lost.
  - The first rule for custodian-set changes could lose committed entries. The Lean model
    produced the counterexamples; the rule is now joint consensus, and both cases are
    regression tests.
- The WebAssembly core test compared the build's version with a literal; it now uses the
  workspace version.
- `cargo fmt --check` passes for the whole workspace again.

### Known limitations

- **Failover:** outbox progress is per node, so a host that takes an object over re-sends
  recent messages with their original message ids. Receivers deduplicate them.
- **Removed hosts:** a removed host can still read entries written before its removal.
- **Byzantine hosts:** custody detects a cheating host and keeps equivocation evidence, but
  does not prevent it.
- **`did:webvh`:** objects are resolved and verified, but Vertep does not yet create, update
  or host `did:webvh` logs. `DocumentPublisher` is the hook for that.
- **Mediator:** the WebSocket client speaks `ws://` only, and the `vt-mediator` binary runs
  one node.

## [0.1.1] - 2026-11-12

### Added

- **Packaging:** READMEs for every crate and npm package, with runnable examples (doctests
  for the crates), and crate metadata (homepage, documentation, keywords, categories).
- **Public site:** published at https://volland.github.io/vertep/ through GitHub Pages.
- **Lean:** the Shapes Equivalence Theorem. The chart shapes accept a projection exactly when
  the chart is well-formed. The verification backlog is archived.

### Changed

- **Standard errors:** `vertep-core` and `vertep-dm-cel` errors implement `Display` and
  `core::error::Error`. `Violations` wraps chart violations.
- **Traits:** `CelValue` derives `PartialEq` and `ir::Data` derives `Default`.

## [0.1.0] - 2026-11-12

The first release: milestones M0 to M6.

### Added

- **M0, SCXML core:**
  - The chart IR, the W3C SCXML interpretation algorithm as a pure `step`, the SCXML format,
    and the null and ECMAScript datamodels.
  - The RDF 1.2 projection with SHACL shapes and content-addressed chart versions.
  - The Lean 4 model with the differential oracle and `vt certify`.
  - The W3C IRP conformance suite.
- **M1, typed authoring:** one type language with JSON Schema, SHACL and TypeScript
  projections, the YAML format, the CEL datamodel, and the `statechart!` and `include_chart!`
  macros with the Rust datamodel.
- **M2, actor runtime:** virtual, invoked and stateless-worker actors, mailboxes and
  transports, and the event journal with compare-and-set appends and a transactional outbox.
  Also durable timers, chart versioning, the tiramemsu and Oxigraph stores, and the runtime
  ontology.
- **M3, agents:** deciders at `vt:decide` states, LLM and tool actors with journaled results,
  capability grants, and LLM-written plan charts run as sandboxed children.
- **M4, cluster:** pluggable membership (static, gossip, etcd, Kubernetes), shard leases with
  fencing epochs, the QUIC transport, standby replication and worker pools.
- **M5, federation:** DID identities (`did:key`, `did:peer`, `did:web`, `did:webvh`),
  authenticated origins, DID-scoped grants, and DIDComm v2 and TSP relay mailboxes and
  transports.
- **M6, WebAssembly and JavaScript:** the core and a browser shell in WebAssembly, the
  `@vertep/web` and `@vertep/dm-ecma` npm packages, and a tiramemsu journal in OPFS.

[0.1.6]: https://github.com/Volland/vertep/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/Volland/vertep/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/Volland/vertep/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/Volland/vertep/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/Volland/vertep/compare/9904604...v0.1.2
[0.1.1]: https://github.com/Volland/vertep/commit/9904604
[0.1.0]: https://github.com/Volland/vertep/commit/85d5d31
