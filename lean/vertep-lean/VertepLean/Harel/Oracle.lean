import VertepLean.Oracle
import VertepLean.Harel.Bridge
import Harel.Conformance

/-!
# The differential oracle through hareL4

`vertep-oracle --via-harel` replays a Rust run through hareL4 instead of vertep-lean's own step
(change `hareL4-rebase`, task 2.3, design R2): the chart is read from N-Quads as before, then
translated by the bridge (`Vertep.Chart.toHarel`) and checked with hareL4's `WellFormed`. The
records are read by hareL4's record reader, which translates Rust's datamodel requests into the
Tape datamodel's, and replayed by `Harel.Conformance.replayRecords` under `Variant.appendixD`.

```
vertep-oracle --via-harel --chart CHART.nq --records RECORDS.jsonl [--out TRACES.jsonl]
  [--compare] [--budget N]
```

Exit codes are those of `vertep-oracle`: `0` traces produced (and, with `--compare`, all equal),
`1` a record failed or differs, `3` an input error, including a chart the bridge refuses.
-/

namespace Vertep.Oracle.ViaHarel

open Lean Harel.Core Harel.Conformance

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

/-- Read a chart from N-Quads and bridge it to hareL4. -/
def load (src : String) : Except String Loaded := do
  let (c, _) ← loadChart src
  let wf ← c.toWFChart
  return ⟨c.datamodel, wf⟩

/-- Replay a run through the bridge. -/
-- @tg: implements:: [[openspec:formal-model#hareL4 Bridge]]
def run (args : List String) : IO UInt32 := do
  let usage := "usage: vertep-oracle --via-harel --chart CHART.nq --records RECORDS.jsonl [--out TRACES.jsonl] [--compare] [--budget N]"
  let (some chartPath, some recPath) := (argOf args "--chart", argOf args "--records")
    | IO.eprintln usage; return 3
  let budget := ((argOf args "--budget").bind String.toNat?).getD 10000
  let L ← match load (← IO.FS.readFile chartPath) with
    | .ok L => pure L
    | .error e => IO.eprintln s!"chart: {e}"; return 3
  let lines := (← IO.FS.readFile recPath).splitOn "\n" |>.filter
    (fun (l : String) => l.toList.any fun c => !c.isWhitespace)
  let recs ← match lines.mapM recordOf with
    | .ok rs => pure rs
    | .error m => IO.eprintln s!"records: {m}"; return 3
  let traces := (replayRecords budget Vertep.Bridge.variant L recs).map fun t =>
    withOriginVerified (t.getObjValD "input") t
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

end Vertep.Oracle.ViaHarel
