import LeanRDF.Parse.NQuads.Parser
import VertepLean.Json
import VertepLean.Harel.Bridge
import VertepLean.Rdf.Reconstruct
import Harel.Conformance

/-!
# The differential oracle

`vertep-oracle` reads a chart as N-Quads of its projection (design D6), decodes it with
`Rdf.fromRDF`, translates it with the bridge (`Vertep.Chart.toHarel`, which checks hareL4's
`WellFormed`), and replays a Rust run given as `OracleRecord` JSON Lines through hareL4
(change `hareL4-rebase`, task 3.1, design R2). The records are read by hareL4's record reader,
which translates Rust's datamodel requests into the Tape datamodel's, and replayed by
`Harel.Conformance.replayRecords` under `Variant.appendixD`. vertep-lean's own step is not
involved.

```
vertep-oracle --chart CHART.nq --records RECORDS.jsonl [--out TRACES.jsonl] [--compare] [--budget N]
```

Exit codes: `0` traces produced (and, with `--compare`, all equal); `1` a record failed or
differs; `3` an input error (unreadable files, a graph that is not the projection of a chart, a
chart the bridge refuses, malformed JSON).
-/

namespace Vertep.Oracle

open Lean Harel.Core Harel.Conformance

/-- Read a chart from N-Quads (graph names ignored). -/
def loadChart (src : String) : Except String Chart := do
  let ds ← match LeanRDF.NQuads.parse src with
    | .ok d => pure d
    | .error e => throw s!"N-Quads: {e}"
  let (c, _) ← Rdf.fromRDF (ds.toList.map (·.triple))
  pure c

/-- Read a chart from N-Quads and bridge it to hareL4. -/
def load (src : String) : Except String Loaded := do
  let c ← loadChart src
  let wf ← c.toWFChart
  return ⟨c.datamodel, wf⟩

/-- The value of option `k`. -/
def argOf (args : List String) (k : String) : Option String :=
  match args.dropWhile (· != k) with
  | _ :: v :: _ => some v
  | _ => none

/-- vertep's `originverified` on the events a macrostep forwards to its invocations. hareL4's
events have no such field; an `autoforward` forwards the macrostep's external event, which is
the record's input, so the flag is the input's. -/
def withOriginVerified (input : Json) (trace : Json) : Json :=
  match (input.getObjValD "Event").getObjValD "originverified", trace.getObjValD "effects" with
  | .bool v, .arr effs =>
    let fix (e : Json) : Json :=
      match e.getObjValD "Forward" with
      | .null => e
      | fwd =>
        let ev := fwd.getObjValD "event"
        Json.mkObj [("Forward", fwd.setObjVal! "event" (ev.setObjVal! "originverified" (.bool v)))]
    trace.setObjVal! "effects" (.arr (effs.map fix))
  | _, _ => trace

/-- Read the records file: one record per non-blank line. -/
def parseRecords (src : String) : Except String (List Record) :=
  ((src.splitOn "\n").filter fun (l : String) => l.toList.any fun c => !c.isWhitespace).mapM recordOf

/-- Replay records through hareL4: one trace per record. -/
def replayAll (budget : Nat) (L : Loaded) (recs : List Record) : List Json :=
  (replayRecords budget Vertep.Bridge.variant L recs).map fun t =>
    withOriginVerified (t.getObjValD "input") t

/-- The command line: exit code, standard output and standard error. -/
-- @tg: implements:: [[openspec:formal-model#Differential Oracle]]
-- @tg: implements:: [[openspec:formal-model#hareL4 Bridge]]
def run (args : List String) : IO UInt32 := do
  let usage := "usage: vertep-oracle --chart CHART.nq --records RECORDS.jsonl [--out TRACES.jsonl] [--compare] [--budget N]"
  let (some chartPath, some recPath) := (argOf args "--chart", argOf args "--records")
    | IO.eprintln usage; return 3
  let budget := ((argOf args "--budget").bind String.toNat?).getD 10000
  let L ← match load (← IO.FS.readFile chartPath) with
    | .ok L => pure L
    | .error e => IO.eprintln s!"chart: {e}"; return 3
  let recs ← match parseRecords (← IO.FS.readFile recPath) with
    | .ok rs => pure rs
    | .error m => IO.eprintln s!"records: {m}"; return 3
  let traces := replayAll budget L recs
  let out := String.join (traces.map (·.compress ++ "\n"))
  match argOf args "--out" with
  | some p => IO.FS.writeFile p out
  | none => IO.print out
  let failed := traces.any fun t => (t.getObjVal? "error").toOption.isSome
  if args.contains "--compare" then
    if let some (i, l, r) := Harel.Conformance.firstDifference recs traces then
      IO.eprintln s!"first differing record: {i}\nharel: {l.compress}\nrust: {r.compress}"
      return 1
  return if failed then 1 else 0

end Vertep.Oracle
