import VertepLean.Oracle
import VertepLean.Harel.Oracle

/-- `vertep-oracle [--via-harel] --chart CHART.nq --records RECORDS.jsonl [--out TRACES.jsonl]
[--compare]`: with `--via-harel` the run is replayed through hareL4 (change `hareL4-rebase`). -/
def main (args : List String) : IO UInt32 :=
  if args.contains "--via-harel" then Vertep.Oracle.ViaHarel.run args else Vertep.Oracle.run args
