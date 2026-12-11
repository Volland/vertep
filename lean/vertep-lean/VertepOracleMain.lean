import VertepLean.Oracle

/-- `vertep-oracle --chart CHART.nq --records RECORDS.jsonl [--out TRACES.jsonl] [--compare]
[--budget N]`: replays a Rust run through hareL4 (change `hareL4-rebase`). -/
def main (args : List String) : IO UInt32 := Vertep.Oracle.run args
