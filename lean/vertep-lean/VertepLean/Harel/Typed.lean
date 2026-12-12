import VertepLean.Harel.Legal
import VertepLean.TypedStep.Basic

/-!
# Typed events through hareL4: the invariant

Task 3.3a of change `hareL4-rebase`. vertep's chart type soundness (`VertepLean/TypedStep`) is
restated as an invariant of hareL4's macrostep (`Harel.Core.Preserves`) over the translated
chart. The Tape store holds no record of the requests issued, but every value a step writes or
raises comes from the entries still on the tape, so the invariant says that

* the entries left on the tape are typed (`TapeOk`), which a step keeps because every datamodel
  operation only drops the first entry;
* the internal queue holds typed events, and the effects hold only typed `send` and `forward`
  events.

This file defines the vocabulary and proves the obligations that need no executable-content
reasoning. The obligations of blocks, guards, `<data>`, `<donedata>` and `<invoke>` follow in 3.3b.
-/

namespace Vertep.Bridge

open Harel.Core Harel.Tape Vertep.Typed

variable (Γ : ChartTyping)

mutual
/-- A tape value as a vertep value (`sym e`, a name with no value yet, is `undefined`). -/
def tvalToValue : TVal → Value
  | .undefined => .undefined
  | .null => .null
  | .bool b => .bool b
  | .num m e => .num m e
  | .str s => .str s
  | .arr vs => .array (tvalsToValues vs)
  | .obj kvs => .object (tfieldsToFields kvs)
  | .sym _ => .undefined
def tvalsToValues : List TVal → List Value
  | [] => []
  | v :: vs => tvalToValue v :: tvalsToValues vs
def tfieldsToFields : List (String × TVal) → List (String × Value)
  | [] => []
  | (k, v) :: kvs => (k, tvalToValue v) :: tfieldsToFields kvs
end

/-- The value an event carries; no data is `undefined`. -/
def dataValue : Option TVal → Value
  | none => .undefined
  | some v => tvalToValue v

/-- An event whose payload fits its declared type. -/
def EvTyped (e : Harel.Core.Event TVal) : Prop := PayloadTyped Γ e.name (dataValue e.data)

/-- A `send` or `forward` effect carries a typed event. -/
def EffTyped : Harel.Core.Effect TVal → Prop
  | .send ev _ _ _ _ data _ => PayloadTyped Γ ev (dataValue data)
  | .forward _ e => EvTyped Γ e
  | _ => True

/-- A tape entry whose answer has the static type the chart checker gave the request. -/
def EntryTyped (e : Harel.Tape.Entry) : Prop :=
  match e.req, e.ans with
  | .expr x, .value v => ValTyped Γ (Γ.expr x) (tvalToValue v)
  | .content t, .value v => ValTyped Γ (Γ.content t) (tvalToValue v)
  | .read x, .value v => ValTyped Γ (Γ.expr x) (tvalToValue v)
  | _, _ => True

/-- The entries left on the tape are typed. -/
def TapeOk (σ : Harel.Tape.Store) : Prop := ∀ e ∈ σ.tape, EntryTyped Γ e

/-- **The typing invariant of a macrostep.** The tape is typed, the queued events are typed and
the effects carry typed events. It does not depend on the event being processed. -/
def Typing {lang : String} (Γ : ChartTyping) : Harel.Core.Invariant (Harel.Tape.Tape lang) :=
  fun _ σ q f => TapeOk Γ σ ∧ (∀ e ∈ q, EvTyped Γ e) ∧ ∀ x ∈ f, EffTyped Γ x

/-- A datamodel operation leaves the tape a suffix of what it was. -/
def Suffix (σ σ' : Harel.Tape.Store) : Prop := ∃ k, σ'.tape = σ.tape.drop k

theorem suffix_refl (σ : Harel.Tape.Store) : Suffix σ σ := ⟨0, by simp⟩

theorem suffix_trans {a b c : Harel.Tape.Store} (h1 : Suffix a b) (h2 : Suffix b c) : Suffix a c := by
  obtain ⟨k, hk⟩ := h1
  obtain ⟨l, hl⟩ := h2
  exact ⟨k + l, by rw [hl, hk, List.drop_drop]⟩

theorem tapeOk_of_suffix {σ σ' : Harel.Tape.Store} (h : Suffix σ σ') (ho : TapeOk Γ σ) : TapeOk Γ σ' := by
  obtain ⟨k, hk⟩ := h
  intro e he
  rw [hk] at he
  exact ho e (List.mem_of_mem_drop he)

theorem op_suffix {α : Type} (σ : Harel.Tape.Store) (r : Harel.Tape.Req)
    (f : Harel.Tape.Ans → Option α) : Suffix σ (Harel.Tape.op σ r f).2 := by
  obtain ⟨tape, pos, fault⟩ := σ
  cases fault with
  | some _ => exact suffix_refl _
  | none =>
    cases tape with
    | nil => exact ⟨0, by simp [Harel.Tape.op, Harel.Tape.Store.latch]⟩
    | cons e rest =>
      simp only [Harel.Tape.op]
      split
      · rename_i hans
        split
        · exact ⟨1, by simp⟩
        · split
          · exact ⟨1, by simp⟩
          · exact ⟨1, by simp [Harel.Tape.Store.latch]⟩
      · exact ⟨0, by simp [Harel.Tape.Store.latch]⟩

/-! ## The obligations that need no executable-content reasoning -/

variable {lang : String}

theorem typing_weaken (ev : Option String) (σ : Harel.Tape.Store) (q : List (Harel.Core.Event TVal))
    (f : List (Harel.Core.Effect TVal)) (h : Typing (lang := lang) Γ ev σ q f) :
    Typing (lang := lang) Γ none σ q f := h

theorem typing_forward (ev : Option String) (σ : Harel.Tape.Store) (q : List (Harel.Core.Event TVal))
    (f : List (Harel.Core.Effect TVal)) (i : String) (e : Harel.Core.Event TVal)
    (h : Typing (lang := lang) Γ ev σ q f) (he : EvTyped Γ e) :
    Typing (lang := lang) Γ ev σ q (f ++ [.forward i e]) := by
  obtain ⟨h1, h2, h3⟩ := h
  refine ⟨h1, h2, ?_⟩
  intro x hx
  rcases List.mem_append.mp hx with hx | hx
  · exact h3 x hx
  · obtain rfl := List.mem_singleton.mp hx
    exact he

theorem typing_uninvoke (ev : Option String) (σ : Harel.Tape.Store) (q : List (Harel.Core.Event TVal))
    (f : List (Harel.Core.Effect TVal)) (i : String) (h : Typing (lang := lang) Γ ev σ q f) :
    Typing (lang := lang) Γ ev σ q (f ++ [.uninvoke i]) := by
  obtain ⟨h1, h2, h3⟩ := h
  refine ⟨h1, h2, ?_⟩
  intro x hx
  rcases List.mem_append.mp hx with hx | hx
  · exact h3 x hx
  · obtain rfl := List.mem_singleton.mp hx
    trivial

theorem typing_pop (ev : Option String) (σ : Harel.Tape.Store) (e : Harel.Core.Event TVal)
    (q : List (Harel.Core.Event TVal)) (f : List (Harel.Core.Effect TVal))
    (h : Typing (lang := lang) Γ ev σ (e :: q) f) :
    EvTyped Γ e ∧ Typing (lang := lang) Γ ev σ q f :=
  ⟨h.2.1 e (List.mem_cons_self ..), h.1, fun x hx => h.2.1 x (List.mem_cons_of_mem _ hx), h.2.2⟩

theorem typing_bind (ev : Option String) (σ : Harel.Tape.Store) (q : List (Harel.Core.Event TVal))
    (f : List (Harel.Core.Effect TVal)) (e : Harel.Core.Event TVal)
    (h : Typing (lang := lang) Γ ev σ q f) :
    Typing (lang := lang) Γ (some e.name) ((Harel.Tape.Tape lang).bindEvent σ e) q f := by
  obtain ⟨h1, h2, h3⟩ := h
  refine ⟨tapeOk_of_suffix Γ ?_ h1, h2, h3⟩
  exact op_suffix σ _ _

/-- A `done.state` event without data, for a parallel state's completion, is typed when the
chart's `done.state.<id>` events accept no data (`ChartOk.doneParallel`). -/
theorem typing_raiseDone {n : Nat} (ids : Fin n → String)
    (hd : ∀ a, PayloadTyped Γ ("done.state." ++ ids a) .undefined)
    (ev : Option String) (σ : Harel.Tape.Store) (q : List (Harel.Core.Event TVal))
    (f : List (Harel.Core.Effect TVal)) (a : Fin n) (h : Typing (lang := lang) Γ ev σ q f) :
    Typing (lang := lang) Γ ev σ
      (q ++ [{ name := "done.state." ++ ids a, type := .platform }]) f := by
  obtain ⟨h1, h2, h3⟩ := h
  refine ⟨h1, ?_, h3⟩
  intro x hx
  rcases List.mem_append.mp hx with hx | hx
  · exact h2 x hx
  · obtain rfl := List.mem_singleton.mp hx
    exact hd a

/-! ## What an answer from the tape is -/

/-- The value `op` returns, when it returns one, is the answer of a matching entry. -/
theorem op_ok {α : Type} (σ : Harel.Tape.Store) (r : Harel.Tape.Req)
    (f : Harel.Tape.Ans → Option α) (x : α) (h : (Harel.Tape.op σ r f).1 = .ok x) :
    ∃ e ∈ σ.tape, e.req.answers r = true ∧ f e.ans = some x := by
  obtain ⟨tape, pos, fault⟩ := σ
  cases fault with
  | some _ => simp [Harel.Tape.op] at h
  | none =>
    cases tape with
    | nil => simp [Harel.Tape.op, Harel.Tape.Store.latch] at h
    | cons e rest =>
      simp only [Harel.Tape.op] at h
      split at h
      · rename_i hans
        refine ⟨e, List.mem_cons_self .., hans, ?_⟩
        split at h
        · simp at h
        · rename_i a ha
          split at h
          · rename_i y hy
            simp at h
            subst h
            exact hy
          · simp at h
      · simp at h

theorem req_beq_expr {r : Harel.Tape.Req} {x : String} (h : (r == .expr x) = true) :
    r = .expr x := by
  cases r <;> first | (exfalso; revert h; intro h; exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | skip
  rename_i y
  have : (y == x) = true := h
  rw [beq_iff_eq.mp this]

theorem req_beq_content {r : Harel.Tape.Req} {x : String} (h : (r == .content x) = true) :
    r = .content x := by
  cases r <;> first | (exfalso; revert h; intro h; exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | skip
  rename_i y
  have : (y == x) = true := h
  rw [beq_iff_eq.mp this]

theorem req_beq_read {r : Harel.Tape.Req} {x : String} (h : (r == .read x) = true) :
    r = .read x := by
  cases r <;> first | (exfalso; revert h; intro h; exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | skip
  rename_i y
  have : (y == x) = true := h
  rw [beq_iff_eq.mp this]

theorem answers_expr {e : Harel.Tape.Entry} {x : String}
    (h : e.req.answers (.expr x) = true) : e.req = .expr x := by
  unfold Harel.Tape.Req.answers at h
  rcases Bool.or_eq_true_iff.mp h with h | h
  · exact req_beq_expr h
  · exfalso; revert h; cases e.req <;> first | (intro h; exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | (rename_i i v; cases v <;> intro h <;> exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h))

theorem answers_content {e : Harel.Tape.Entry} {x : String}
    (h : e.req.answers (.content x) = true) : e.req = .content x := by
  unfold Harel.Tape.Req.answers at h
  rcases Bool.or_eq_true_iff.mp h with h | h
  · exact req_beq_content h
  · exfalso; revert h; cases e.req <;> first | (intro h; exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | (rename_i i v; cases v <;> intro h <;> exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h))

theorem answers_read {e : Harel.Tape.Entry} {x : String}
    (h : e.req.answers (.read x) = true) : e.req = .read x ∨ ∃ y, e.req = .expr y ∧ y = x := by
  unfold Harel.Tape.Req.answers at h
  rcases Bool.or_eq_true_iff.mp h with h | h
  · exact .inl (req_beq_read h)
  · right
    revert h
    cases hq : e.req <;> first | (intro h; exfalso; exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | (rename_i i v; cases v <;> intro h <;> exfalso <;> exact Bool.noConfusion (Eq.trans (Eq.symm (by rfl)) h)) | skip
    rename_i y
    intro h
    exact ⟨y, rfl, beq_iff_eq.mp h⟩

theorem valAns_value {a : Harel.Tape.Ans} {v : TVal} (h : Harel.Tape.valAns a = some v) :
    a = .value v := by
  cases a <;> simp_all [Harel.Tape.valAns]

theorem evalExpr_typed (x : String) (σ : Harel.Tape.Store) (ctx : Ctx) (v : TVal)
    (ho : TapeOk Γ σ) (h : ((Harel.Tape.Tape lang).evalExpr σ ctx x).1 = .ok v) :
    ValTyped Γ (Γ.expr x) (tvalToValue v) := by
  obtain ⟨e, he, hans, hf⟩ := op_ok σ _ _ v h
  have ht := ho e he
  have h1 := answers_expr hans
  have h2 := valAns_value hf
  unfold EntryTyped at ht
  rw [h1, h2] at ht
  exact ht

theorem evalContent_typed (t : String) (σ : Harel.Tape.Store) (v : TVal)
    (ho : TapeOk Γ σ) (h : ((Harel.Tape.Tape lang).evalContent σ t).1 = .ok v) :
    ValTyped Γ (Γ.content t) (tvalToValue v) := by
  obtain ⟨e, he, hans, hf⟩ := op_ok σ _ _ v h
  have ht := ho e he
  have h1 := answers_content hans
  have h2 := valAns_value hf
  unfold EntryTyped at ht
  rw [h1, h2] at ht
  exact ht

theorem read_typed (x : String) (σ : Harel.Tape.Store) (ctx : Ctx) (v : TVal)
    (ho : TapeOk Γ σ) (h : ((Harel.Tape.Tape lang).read σ ctx x).1 = .ok v) :
    ValTyped Γ (Γ.expr x) (tvalToValue v) := by
  obtain ⟨e, he, hans, hf⟩ := op_ok σ _ _ v h
  have ht := ho e he
  have h2 := valAns_value hf
  unfold EntryTyped at ht
  rcases answers_read hans with h1 | ⟨y, h1, rfl⟩ <;> rw [h1, h2] at ht <;> exact ht

end Vertep.Bridge
