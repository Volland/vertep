import Lean.Data.Json
import VertepLean.Tape

/-!
# JSON helpers for serde's representation

Readers for serde's default (externally tagged) representation, and the JSON encoding of a
`Value`, as the type declarations of `crates/vertep-core/src/datamodel.rs` use them. Numbers are
read exactly as JSON decimals and written as decimals (`1.5`, `2`); Rust reads both as `f64`.
The oracle's own records and traces are read and written by hareL4's `Harel.Conformance`.
-/

namespace Vertep.Json

open Lean (Json JsonNumber)

abbrev R := Except String

def field (j : Json) (k : String) : R Json := j.getObjVal? k

/-- An optional field: absent and `null` are `none` (serde `Option` and `#[serde(default)]`). -/
def optField (j : Json) (k : String) : Option Json :=
  match j.getObjVal? k with
  | .ok .null => none
  | .ok v => some v
  | .error _ => none

def str (j : Json) (k : String) : R String := do (← field j k).getStr?
def optStr (j : Json) (k : String) : R (Option String) :=
  match optField j k with
  | some v => do pure (some (← v.getStr?))
  | none => pure none
def nat (j : Json) (k : String) : R Nat := do (← field j k).getNat?
def bool (j : Json) (k : String) : R Bool := do (← field j k).getBool?
def arr (j : Json) (k : String) : R (List Json) := do pure (← (← field j k).getArr?).toList

/-- An externally tagged enum value: the tag and its content (`null` for unit variants). -/
def tagged (j : Json) : R (String × Json) :=
  match j with
  | .str s => pure (s, .null)
  | .obj kvs => match kvs.toList with
    | [(k, v)] => pure (k, v)
    | _ => throw s!"expected a single-key object, got {j.compress}"
  | _ => throw s!"expected an enum value, got {j.compress}"

def optJ {α : Type} (f : α → Json) : Option α → Json
  | some a => f a
  | none => .null

/-! ## Values and events -/

partial def valueFromJson (j : Json) : R Value := do
  match ← tagged j with
  | ("Undefined", _) => pure .undefined
  | ("Null", _) => pure .null
  | ("Bool", b) => pure (.bool (← b.getBool?))
  | ("Number", n) =>
    let n ← n.getNum?
    pure (Value.number n.mantissa n.exponent)
  | ("String", s) => pure (.str (← s.getStr?))
  | ("Array", a) => pure (.array (← (← a.getArr?).toList.mapM valueFromJson))
  | ("Object", o) =>
    pure (.object (← (← o.getArr?).toList.mapM fun kv => do
      let kv ← kv.getArr?
      match kv.toList with
      | [k, v] => pure ((← k.getStr?), (← valueFromJson v))
      | _ => throw "an object entry is a [key, value] pair"))
  | (t, _) => throw s!"unknown value variant {t}"

partial def valueToJson : Value → Json
  | .undefined => .str "Undefined"
  | .null => .str "Null"
  | .bool b => .mkObj [("Bool", .bool b)]
  | .num m e => .mkObj [("Number", .num ⟨m, e⟩)]
  | .str s => .mkObj [("String", .str s)]
  | .array vs => .mkObj [("Array", .arr (vs.map valueToJson).toArray)]
  | .object kvs => .mkObj [("Object", .arr (kvs.map fun (k, v) => Lean.Json.arr #[.str k, valueToJson v]).toArray)]
