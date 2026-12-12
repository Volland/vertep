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

/-! ## Typed evaluation -/

open Harel.Core in
/-- The typing invariant of an executable-content state. -/
def Holds (st : ExState (Harel.Tape.Tape lang)) : Prop :=
  TapeOk Γ st.store ∧ (∀ e ∈ st.internal, EvTyped Γ e) ∧ ∀ x ∈ st.effects, EffTyped Γ x

/-- The platform events of the core carry typed data (`ChartOk.errors`): the `error.execution`
of a failed operation and the `error.communication` of an unreachable target. -/
structure Plat (Γ : ChartTyping) (lang : String) : Prop where
  err : ∀ e : DmError, EvTyped Γ (errorEventOf (D := Harel.Tape.Tape lang) e)
  comm : ∀ sid, EvTyped Γ (commErrorEvent (D := Harel.Tape.Tape lang) sid)

open Harel.Core in
/-- An evaluation keeps the invariant whatever it does, and its result, when it has one, has
property `Q`. -/
def Pres {α : Type} (m : Harel.Core.EM (Harel.Tape.Tape lang) α) (Q : α → Prop) : Prop :=
  ∀ st, Holds Γ st → Holds Γ (Harel.Core.EM.run m st).2 ∧ ∀ a, (Harel.Core.EM.run m st).1 = .ok a → Q a

open Harel.Core in
theorem pres_pure {α : Type} (a : α) (Q : α → Prop) (h : Q a) :
    Pres Γ (pure a : Harel.Core.EM (Harel.Tape.Tape lang) α) Q := by
  intro st hs
  exact ⟨hs, fun b hb => by
    have h' : (Except.ok a : Except Harel.Core.DmError α) = .ok b := hb
    cases h'
    exact h⟩

open Harel.Core in
theorem run_bind {α β : Type} (m : Harel.Core.EM (Harel.Tape.Tape lang) α) (k : α → Harel.Core.EM (Harel.Tape.Tape lang) β)
    (st : ExState (Harel.Tape.Tape lang)) :
    Harel.Core.EM.run (m >>= k : Harel.Core.EM (Harel.Tape.Tape lang) β) st =
      match Harel.Core.EM.run m st with
      | (.ok a, st') => Harel.Core.EM.run (k a) st'
      | (.error e, st') => (.error e, st') := by
  unfold Harel.Core.EM.run
  simp only [bind, ExceptT.bind, ExceptT.mk, ExceptT.run, ExceptT.bindCont, StateT.bind]
  rcases hm : m st with ⟨r, s'⟩
  cases r <;> simp <;> rfl

open Harel.Core in
theorem pres_bind {α β : Type} {m : Harel.Core.EM (Harel.Tape.Tape lang) α}
    {k : α → Harel.Core.EM (Harel.Tape.Tape lang) β} {Q : α → Prop} {R : β → Prop}
    (hm : Pres Γ m Q) (hk : ∀ a, Q a → Pres Γ (k a) R) :
    Pres Γ (m >>= k : Harel.Core.EM (Harel.Tape.Tape lang) β) R := by
  intro st hs
  rw [run_bind]
  obtain ⟨h1, h2⟩ := hm st hs
  rcases hr : Harel.Core.EM.run m st with ⟨r, st'⟩
  rw [hr] at h1 h2
  cases r with
  | ok a => exact hk a (h2 a rfl) st' h1
  | error e => exact ⟨h1, fun a ha => by cases ha⟩

open Harel.Core in
theorem pres_throw {α : Type} (e : DmError) (Q : α → Prop) :
    Pres Γ (throw e : Harel.Core.EM (Harel.Tape.Tape lang) α) Q := by
  intro st hs
  exact ⟨hs, fun a ha => by cases ha⟩

open Harel.Core in
/-- A datamodel operation that only consumes tape entries keeps the invariant; its result has
property `Q` whenever the tape is typed. -/
theorem pres_dm {α : Type} (f : Harel.Tape.Store → Except DmError α × Harel.Tape.Store)
    (Q : α → Prop) (hf : ∀ s, Suffix s (f s).2)
    (hq : ∀ s, TapeOk Γ s → ∀ a, (f s).1 = .ok a → Q a) :
    Pres Γ (EM.dm (D := Harel.Tape.Tape lang) f) Q := by
  intro st hs
  obtain ⟨h1, h2, h3⟩ := hs
  exact ⟨⟨tapeOk_of_suffix Γ (hf st.store) h1, h2, h3⟩, fun a ha => hq _ h1 a ha⟩

/-! ## The datamodel operations -/

section ops

variable (s : Harel.Tape.Store) (ctx : Harel.Core.Ctx)

theorem suffix_evalCond (e : String) : Suffix s ((Harel.Tape.Tape lang).evalCond s ctx e).2 := by
  show Suffix s (match Harel.Tape.inStateId e with
    | some id => (Except.ok (ctx.inState id), s)
    | none => Harel.Tape.op s (.cond e) Harel.Tape.boolAns).2
  split
  · exact suffix_refl _
  · exact op_suffix _ _ _

theorem suffix_evalExpr (e : String) : Suffix s ((Harel.Tape.Tape lang).evalExpr s ctx e).2 :=
  op_suffix _ _ _

theorem suffix_read (l : String) : Suffix s ((Harel.Tape.Tape lang).read s ctx l).2 :=
  op_suffix _ _ _

theorem suffix_assign (l : String) (v : TVal) :
    Suffix s ((Harel.Tape.Tape lang).assign s ctx l v).2 := op_suffix _ _ _

theorem suffix_bindLoc (l : String) (v : TVal) :
    Suffix s ((Harel.Tape.Tape lang).bindLoc s l v).2 := op_suffix _ _ _

theorem suffix_declare (id : String) (v : Option TVal) :
    Suffix s ((Harel.Tape.Tape lang).declare s id v).2 := op_suffix _ _ _

theorem suffix_evalContent (t : String) :
    Suffix s ((Harel.Tape.Tape lang).evalContent s t).2 := op_suffix _ _ _

end ops

/-! ## Evaluation of attributes, contents and payloads -/

section eval

open Harel.Core

abbrev TDm (lang : String) := Harel.Tape.Tape lang

variable (ctx : Ctx)

theorem pres_evalExprM (x : String) :
    Pres Γ (EM.dm (D := TDm lang) fun s => (TDm lang).evalExpr s ctx x)
      (fun v => ValTyped Γ (Γ.expr x) (tvalToValue v)) := by
  apply pres_dm
  · intro s; exact suffix_evalExpr s ctx x
  · intro s hs a ha; exact evalExpr_typed Γ x s ctx a hs ha

theorem pres_readM (x : String) :
    Pres Γ (EM.dm (D := TDm lang) fun s => (TDm lang).read s ctx x)
      (fun v => ValTyped Γ (Γ.expr x) (tvalToValue v)) := by
  apply pres_dm
  · intro s; exact suffix_read s ctx x
  · intro s hs a ha; exact read_typed Γ x s ctx a hs ha

theorem pres_evalLitOrExpr (x : LitOrExpr (TDm lang)) :
    Pres Γ (evalLitOrExpr ctx x) (fun r => ∀ m, x = .lit m → r = m) := by
  cases x with
  | lit s => exact pres_pure Γ s _ (fun m h => by cases h; rfl)
  | expr e =>
    simp only [evalLitOrExpr]
    refine pres_bind Γ (Q := fun _ => True) ?_ ?_
    · exact pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx e) (fun _ _ _ _ => trivial)
    · intro v _
      cases (TDm lang).toStr v with
      | some s => exact pres_pure Γ s _ (fun m h => by cases h)
      | none => exact pres_throw Γ _ _

theorem pres_map {α β : Type} {m : Harel.Core.EM (TDm lang) α} {Q : α → Prop} {f : α → β} {R : β → Prop}
    (hm : Pres Γ m Q) (hf : ∀ a, Q a → R (f a)) : Pres Γ (f <$> m : Harel.Core.EM (TDm lang) β) R := by
  rw [map_eq_pure_bind]
  exact pres_bind Γ hm fun a ha => pres_pure Γ _ _ (hf a ha)

theorem pres_evalOpt (x : Option (LitOrExpr (TDm lang))) :
    Pres Γ (evalOpt ctx x)
      (fun r => (∀ m, x = some (.lit m) → r = some m) ∧ (x = none → r = none)) := by
  cases x with
  | none => exact pres_pure Γ _ _ ⟨fun m h => (by cases h), fun _ => rfl⟩
  | some y =>
    simp only [evalOpt]
    exact pres_map Γ (pres_evalLitOrExpr Γ ctx y) fun a ha =>
      ⟨fun m h => (by cases h; rw [ha m rfl]), fun h => (by cases h)⟩

/-- Pointwise `Q` on two lists. -/
inductive All2 {α β : Type} (Q : α → β → Prop) : List α → List β → Prop
  | nil : All2 Q [] []
  | cons {a b l m} : Q a b → All2 Q l m → All2 Q (a :: l) (b :: m)

/-- The value of a `<content>` has the static type of its source. -/
def ContentVal : Harel.Core.Content (TDm lang) → TVal → Prop
  | .expr e, v => ValTyped Γ (Γ.expr e) (tvalToValue v)
  | .text t, v => ValTyped Γ (Γ.content t) (tvalToValue v)
  | .markup _, _ => True

theorem pres_evalContent (c : Harel.Core.Content (TDm lang)) :
    Pres Γ (evalContent ctx c) (ContentVal Γ c) := by
  cases c with
  | expr e =>
    exact pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx e)
      (fun s hs a ha => evalExpr_typed Γ e s ctx a hs ha)
  | text t =>
    exact pres_dm Γ _ _ (fun s => suffix_evalContent s t)
      (fun s hs a ha => evalContent_typed Γ t s a hs ha)
  | markup m =>
    exact pres_dm Γ _ _ (fun s => suffix_evalContent s _) (fun _ _ _ _ => trivial)

theorem pres_mapM {α β : Type} (f : α → Harel.Core.EM (TDm lang) β) (Q : α → β → Prop)
    (hf : ∀ a, Pres Γ (f a) (Q a)) :
    ∀ l : List α, Pres Γ (l.mapM f) (All2 Q l)
  | [] => by
    simp only [List.mapM_nil]
    exact pres_pure Γ [] _ All2.nil
  | a :: l => by
    simp only [List.mapM_cons]
    refine pres_bind Γ (hf a) fun b hb => ?_
    refine pres_bind Γ (pres_mapM f Q hf l) fun bs hbs => ?_
    exact pres_pure Γ (b :: bs) _ (All2.cons hb hbs)

/-- What a `<param>` evaluates to: its name and a value typed by its source. -/
def ParamVal (p : Harel.Core.Param (TDm lang)) : String × TVal → Prop
  | (k, v) => k = p.name ∧ match p.value with
    | Sum.inl e => ValTyped Γ (Γ.expr e) (tvalToValue v)
    | Sum.inr l => ValTyped Γ (Γ.expr l) (tvalToValue v)

theorem pres_evalParam (p : Harel.Core.Param (TDm lang)) : Pres Γ (evalParam ctx p) (ParamVal Γ p) := by
  unfold evalParam
  cases hp : p.value with
  | inl e =>
    simp only
    refine pres_bind Γ (Q := fun v => ValTyped Γ (Γ.expr e) (tvalToValue v)) ?_ ?_
    · exact pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx e)
        (fun s hs a ha => evalExpr_typed Γ e s ctx a hs ha)
    · intro v hv
      exact pres_pure Γ _ _ ⟨rfl, by simpa [hp] using hv⟩
  | inr l =>
    simp only
    refine pres_bind Γ (Q := fun v => ValTyped Γ (Γ.expr l) (tvalToValue v)) ?_ ?_
    · exact pres_dm Γ _ _ (fun s => suffix_read s ctx l)
        (fun s hs a ha => read_typed Γ l s ctx a hs ha)
    · intro v hv
      exact pres_pure Γ _ _ ⟨rfl, by simpa [hp] using hv⟩

/-- The payloads `evalPayload` can compute from typed answers. -/
def PayT (names : List String) (ps : List (Harel.Core.Param (TDm lang)))
    (c : Option (Harel.Core.Content (TDm lang))) (d : Option TVal) : Prop :=
  match c with
  | some ct => ∃ v, d = some v ∧ ContentVal Γ ct v
  | none =>
    (names.isEmpty = true ∧ ps.isEmpty = true ∧ d = none) ∨
      ¬(names.isEmpty = true ∧ ps.isEmpty = true) ∧
        ∃ nl pv, All2 (fun l (kv : String × TVal) => kv.1 = l ∧ ValTyped Γ (Γ.expr l) (tvalToValue kv.2))
          names nl ∧ All2 (ParamVal Γ) ps pv ∧ d = some (.obj (nl ++ pv))

theorem pres_evalPayload (names : List String) (ps : List (Harel.Core.Param (TDm lang)))
    (c : Option (Harel.Core.Content (TDm lang))) :
    Pres Γ (evalPayload ctx names ps c) (PayT Γ names ps c) := by
  unfold evalPayload
  cases c with
  | some ct =>
    simp only
    refine pres_bind Γ (pres_evalContent Γ ctx ct) fun v hv => ?_
    exact pres_pure Γ _ _ ⟨v, rfl, hv⟩
  | none =>
    simp only
    split
    · rename_i h
      refine pres_pure Γ _ _ (Or.inl ?_)
      simp only [Bool.and_eq_true] at h
      exact ⟨h.1, h.2, rfl⟩
    · rename_i h
      refine pres_bind Γ (Q := All2 (fun l (kv : String × TVal) =>
        kv.1 = l ∧ ValTyped Γ (Γ.expr l) (tvalToValue kv.2)) names)
        (pres_mapM Γ _ (fun l (kv : String × TVal) => kv.1 = l ∧ ValTyped Γ (Γ.expr l) (tvalToValue kv.2)) ?_ names) ?_
      · intro l
        refine pres_bind Γ (pres_readM Γ ctx l) fun v hv => ?_
        exact pres_pure Γ _ _ ⟨rfl, hv⟩
      · intro nl hnl
        refine pres_bind Γ (pres_mapM Γ _ (ParamVal Γ) (pres_evalParam Γ ctx) ps) fun pv hpv => ?_
        exact pres_pure Γ _ _ (Or.inr ⟨fun hh => h (by simp only [Bool.and_eq_true]; exact hh), nl, pv, hnl, hpv, rfl⟩)

theorem pres_modifyEx (f : ExState (TDm lang) → ExState (TDm lang))
    (hf : ∀ st, Holds Γ st → Holds Γ (f st)) :
    Pres Γ (EM.modifyEx f : Harel.Core.EM (TDm lang) Unit) (fun _ => True) :=
  fun st hs => ⟨hf st hs, fun _ _ => trivial⟩

theorem pres_getEx : Pres Γ (EM.getEx : Harel.Core.EM (TDm lang) (ExState (TDm lang)))
    (fun _ => True) :=
  fun _ hs => ⟨hs, fun _ _ => trivial⟩

/-- The checks of a `<send>`: every payload it can compute fits every event name it can carry. -/
def SendT (s : Harel.Core.Send (TDm lang)) : Prop :=
  ∀ ev d, (∀ m, s.event = some (LitOrExpr.lit m) → ev = m) → (s.event = none → ev = "") →
    PayT Γ s.namelist s.params s.content d → PayloadTyped Γ ev (dataValue d)

theorem holds_enqueue {st : ExState (TDm lang)} (h : Holds Γ st) {e : Harel.Core.Event TVal}
    (he : EvTyped Γ e) : Holds Γ (st.enqueue e) := by
  obtain ⟨h1, h2, h3⟩ := h
  refine ⟨h1, ?_, h3⟩
  intro x hx
  rcases List.mem_append.mp hx with hx | hx
  · exact h2 x hx
  · obtain rfl := List.mem_singleton.mp hx
    exact he

theorem holds_emit {st : ExState (TDm lang)} (h : Holds Γ st) {f : Harel.Core.Effect TVal}
    (hf : EffTyped Γ f) : Holds Γ (st.emit f) := by
  obtain ⟨h1, h2, h3⟩ := h
  refine ⟨h1, h2, ?_⟩
  intro x hx
  rcases List.mem_append.mp hx with hx | hx
  · exact h3 x hx
  · obtain rfl := List.mem_singleton.mp hx
    exact hf

theorem holds_raiseError (hP : Plat Γ lang) {st : ExState (TDm lang)} (h : Holds Γ st)
    (e : DmError) : Holds Γ (st.raiseError e) :=
  holds_enqueue Γ h (hP.err e)

theorem pres_mono {α : Type} {m : Harel.Core.EM (TDm lang) α} {Q R : α → Prop}
    (h : Pres Γ m Q) (hq : ∀ a, Q a → R a) : Pres Γ m R :=
  fun st hs => ⟨(h st hs).1, fun a ha => hq a ((h st hs).2 a ha)⟩

theorem pres_fail_bind {α β : Type} (k : α → Harel.Core.EM (TDm lang) β) (Q : β → Prop) :
    Pres Γ ((EM.fail : Harel.Core.EM (TDm lang) α) >>= k) Q := by
  intro st hs
  rw [run_bind]
  have h : Harel.Core.EM.run (EM.fail : Harel.Core.EM (TDm lang) α) st =
      (Except.error { message := "execution error" }, st) := rfl
  rw [h]
  exact ⟨hs, fun a ha => by cases ha⟩

/-- The end of `sendRest`, once the event name, target, type and delay are known. -/
def sendTail (ctx : Ctx) (s : Harel.Core.Send (TDm lang)) (sid : String) (exposed : Bool)
    (ev : String) (target type : Option String) (delay : Nat) : Harel.Core.EM (TDm lang) Unit := do
  let data ← evalPayload ctx s.namelist s.params s.content
  if !scxmlType type || !(target.all fun t => t.startsWith "#_" || t.contains ':') then
    EM.fail
  if target == some "#_internal" && delay == 0 then
    let shown := if exposed then some sid else none
    EM.modifyEx (·.enqueue { name := ev, type := .internal, sendid := shown, data := data })
  else
    EM.modifyEx fun st =>
      if st.reaches target then
        { (st.emit (.send ev target type sid delay data exposed)) with
          sendIds := st.sendIds ++ [sid] }
      else st.enqueue (commErrorEvent sid)

theorem pres_sendTail (hP : Plat Γ lang) (s : Harel.Core.Send (TDm lang)) (sid : String)
    (exposed : Bool) (hS : SendT Γ s) (ev : String)
    (hev : (∀ m, s.event = some (LitOrExpr.lit m) → ev = m) ∧ (s.event = none → ev = ""))
    (target type : Option String) (delay : Nat) :
    Pres Γ (sendTail ctx s sid exposed ev target type delay) (fun _ => True) := by
  unfold sendTail
  refine pres_bind Γ (pres_evalPayload Γ ctx s.namelist s.params s.content) fun data hd => ?_
  have hty : PayloadTyped Γ ev (dataValue data) := hS ev data hev.1 hev.2 hd
  dsimp only
  split
  · exact pres_fail_bind Γ _ _
  · split
    · exact pres_mono Γ (pres_modifyEx Γ _ fun st hst => holds_enqueue Γ hst hty) fun _ _ => trivial
    · refine pres_mono Γ (pres_modifyEx Γ _ fun st hst => ?_) fun _ _ => trivial
      split
      · exact holds_emit Γ hst hty
      · exact holds_enqueue Γ hst (hP.comm sid)

theorem pres_sendRest (hP : Plat Γ lang) (s : Harel.Core.Send (TDm lang)) (sid : String)
    (exposed : Bool) (hS : SendT Γ s) : Pres Γ (sendRest ctx s sid exposed) (fun _ => True) := by
  unfold sendRest
  refine pres_bind Γ (Q := fun ev => (∀ m, s.event = some (LitOrExpr.lit m) → ev = m) ∧
      (s.event = none → ev = "")) ?_ ?_
  · refine pres_map Γ (pres_evalOpt Γ ctx s.event) fun r hr => ⟨?_, ?_⟩
    · intro m hm; rw [hr.1 m hm]; rfl
    · intro hn; rw [hr.2 hn]; rfl
  intro ev hev
  refine pres_bind Γ (Q := fun _ => True) (pres_mono Γ (pres_evalOpt Γ ctx s.target) fun _ _ => trivial) ?_
  intro target _
  refine pres_bind Γ (Q := fun _ => True) (pres_mono Γ (pres_evalOpt Γ ctx s.type) fun _ _ => trivial) ?_
  intro type _
  dsimp only
  cases hd : s.delay with
  | none =>
    simp only [pure_bind]
    exact pres_sendTail Γ ctx hP s sid exposed hS ev hev target type 0
  | some x =>
    simp only
    refine pres_bind Γ (Q := fun _ => True) (pres_mono Γ (pres_evalLitOrExpr Γ ctx x) fun _ _ => trivial) ?_
    intro dstr _
    cases parseDelay dstr with
    | none => exact pres_fail_bind Γ _ _
    | some d =>
      simp only [pure_bind]
      exact pres_sendTail Γ ctx hP s sid exposed hS ev hev target type d

theorem run_tryCatch {α : Type} (m : Harel.Core.EM (TDm lang) α)
    (h : DmError → Harel.Core.EM (TDm lang) α) (st : ExState (TDm lang)) :
    Harel.Core.EM.run (tryCatch m h) st =
      match Harel.Core.EM.run m st with
      | (.ok a, st') => (.ok a, st')
      | (.error e, st') => Harel.Core.EM.run (h e) st' := by
  unfold Harel.Core.EM.run
  show (ExceptT.tryCatch m h).run st = _
  unfold ExceptT.tryCatch ExceptT.run
  simp only [ExceptT.mk]
  simp only [bind, StateT.bind]
  rcases hm : m st with ⟨r, s'⟩
  cases r <;> rfl

theorem pres_tryCatch {α : Type} {m : Harel.Core.EM (TDm lang) α} {Q : α → Prop}
    {h : DmError → Harel.Core.EM (TDm lang) α} (hm : Pres Γ m Q) (hh : ∀ e, Pres Γ (h e) Q) :
    Pres Γ (tryCatch m h : Harel.Core.EM (TDm lang) α) Q := by
  intro st hs
  rw [run_tryCatch]
  obtain ⟨h1, h2⟩ := hm st hs
  rcases hr : Harel.Core.EM.run m st with ⟨r, st'⟩
  rw [hr] at h1 h2
  cases r with
  | ok a => exact ⟨h1, fun b hb => by cases hb; exact h2 a rfl⟩
  | error e => exact hh e st' h1

theorem pres_freshSendId : Pres Γ (freshSendId : Harel.Core.EM (TDm lang) String)
    (fun _ => True) := by
  unfold freshSendId
  refine pres_bind Γ (Q := fun _ => True) (pres_getEx Γ) fun st _ => ?_
  refine pres_bind Γ (Q := fun _ => True) (pres_modifyEx Γ _ fun st hst => hst) fun _ _ => ?_
  exact pres_pure Γ _ _ trivial

theorem pres_evalSend (hP : Plat Γ lang) (s : Harel.Core.Send (TDm lang)) (hS : SendT Γ s) :
    Pres Γ (evalSend ctx s) (fun _ => True) := by
  have hT : ∀ sid exposed, Pres Γ (tryCatch (sendRest ctx s sid exposed)
      fun e => throw { e with sendid := some sid } : Harel.Core.EM (TDm lang) Unit) (fun _ => True) :=
    fun sid exposed => pres_tryCatch Γ (pres_sendRest Γ ctx hP s sid exposed hS)
      fun e => pres_throw Γ _ _
  unfold evalSend
  dsimp only
  cases s.id with
  | lit i =>
    simp only [pure_bind]
    exact hT i true
  | none =>
    refine pres_bind Γ (Q := fun _ => True) (pres_freshSendId Γ) fun i _ => ?_
    simp only [pure_bind]
    exact hT i false
  | loc l =>
    refine pres_bind Γ (Q := fun _ => True) (pres_freshSendId Γ) fun i _ => ?_
    refine pres_bind Γ (Q := fun _ => True) ?_ fun _ _ => ?_
    · exact pres_tryCatch Γ
        (pres_dm Γ _ _ (fun s => suffix_assign s ctx l _) (fun _ _ _ _ => trivial))
        fun e => pres_throw Γ _ _
    · simp only [pure_bind]
      exact hT i true

/-! ## Executable content -/

mutual
/-- The events an action can emit are typed (the executable-content checks of the chart, over
hareL4's actions). -/
def ActOk : Harel.Core.Action (TDm lang) → Prop
  | .raise e => PayloadTyped Γ e .undefined
  | .send s => SendT Γ s
  | .cond cl => ClausesOk cl
  | .foreach _ _ _ body => ActsOk body
  | .log .. => True
  | .assign .. => True
  | .script _ => True
  | .cancel _ => True
  | .foreign _ => True
def ActsOk : List (Harel.Core.Action (TDm lang)) → Prop
  | [] => True
  | a :: as => ActOk a ∧ ActsOk as
def ClausesOk : List (Harel.Core.Clause (TDm lang)) → Prop
  | [] => True
  | .mk _ b :: cs => ActsOk b ∧ ClausesOk cs
end

/-- A state function that keeps the invariant. -/
def HoldsD (f : ExState (TDm lang) → ExState (TDm lang)) : Prop :=
  ∀ st, Holds Γ st → Holds Γ (f st)

/-- A state transformer that keeps the invariant. -/
def HoldsP (f : ExState (TDm lang) → ExState (TDm lang) × Bool) : Prop :=
  ∀ st, Holds Γ st → Holds Γ (f st).1

theorem holds_runEM (hP : Plat Γ lang) {m : Harel.Core.EM (TDm lang) Unit} {Q : Unit → Prop}
    (hm : Pres Γ m Q) : HoldsP Γ (runEM m) := by
  intro st hs
  unfold runEM
  obtain ⟨h1, -⟩ := hm st hs
  rcases hr : Harel.Core.EM.run m st with ⟨r, st'⟩
  rw [hr] at h1
  cases r with
  | ok a => exact h1
  | error e => exact holds_raiseError Γ hP h1 e

theorem pres_evalAtomic (hP : Plat Γ lang) (a : Harel.Core.Action (TDm lang)) (ha : ActOk Γ a) :
    Pres Γ (evalAtomic ctx a) (fun _ => True) := by
  cases a with
  | raise e =>
    exact pres_mono Γ (pres_modifyEx Γ _ fun st hst => holds_enqueue Γ hst ha) fun _ _ => trivial
  | log label expr =>
    unfold evalAtomic
    dsimp only
    cases expr with
    | none =>
      simp only [pure_bind]
      exact pres_mono Γ (pres_modifyEx Γ _ fun st hst => holds_emit Γ hst trivial) fun _ _ => trivial
    | some e =>
      refine pres_bind Γ (Q := fun _ => True)
        (pres_map Γ (pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx e) (fun _ _ _ _ => trivial))
          fun _ _ => trivial) fun v _ => ?_
      exact pres_mono Γ (pres_modifyEx Γ _ fun st hst => holds_emit Γ hst trivial) fun _ _ => trivial
  | assign l c =>
    unfold evalAtomic
    refine pres_bind Γ (Q := fun _ => True) (pres_mono Γ (pres_evalContent Γ ctx c) fun _ _ => trivial)
      fun v _ => ?_
    exact pres_dm Γ _ _ (fun s => suffix_assign s ctx l v) (fun _ _ _ _ => trivial)
  | script e =>
    unfold evalAtomic
    exact pres_bind Γ (Q := fun _ => True)
      (pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx e) (fun _ _ _ _ => trivial))
      fun _ _ => pres_pure Γ _ _ trivial
  | send s => exact pres_evalSend Γ ctx hP s ha
  | cancel x =>
    unfold evalAtomic
    refine pres_bind Γ (Q := fun _ => True) (pres_mono Γ (pres_evalLitOrExpr Γ ctx x) fun _ _ => trivial)
      fun i _ => ?_
    exact pres_mono Γ (pres_modifyEx Γ _ fun st hst => holds_emit Γ hst trivial) fun _ _ => trivial
  | foreign _ => exact pres_pure Γ _ _ trivial
  | cond _ => exact pres_pure Γ _ _ trivial
  | foreach a i x b => exact pres_pure Γ _ _ trivial

theorem pres_bindItem (item : String) (index : Option String) (v : TVal) (k : Nat) :
    Pres Γ (bindItem (D := TDm lang) item index v k) (fun _ => True) := by
  unfold bindItem
  refine pres_bind Γ (Q := fun _ => True)
    (pres_dm Γ _ _ (fun s => suffix_bindLoc s item v) (fun _ _ _ _ => trivial)) fun _ _ => ?_
  cases index with
  | none => exact pres_pure Γ _ _ trivial
  | some l =>
    exact pres_dm Γ _ _ (fun s => suffix_bindLoc s l _) (fun _ _ _ _ => trivial)

theorem foreachFold_holds (hP : Plat Γ lang) (g : ExState (TDm lang) → ExState (TDm lang) × Bool)
    (hg : HoldsP Γ g) (item : String) (index : Option String) :
    ∀ (vs : List TVal) (acc : ExState (TDm lang) × Bool × Nat), Holds Γ acc.1 →
      Holds Γ (foreachFold g item index vs acc).1
  | [], acc, h => h
  | v :: vs, acc, h => by
    simp only [foreachFold]
    show Holds Γ (foreachFold g item index vs _).1
    apply foreachFold_holds hP g hg item index vs
    dsimp only
    split
    · have hb := holds_runEM Γ hP (pres_bindItem Γ item index v acc.2.2) acc.1 h
      split
      · rename_i st1 hr
        rw [hr] at hb
        exact hb
      · rename_i st1 hr
        rw [hr] at hb
        exact hg _ hb
    · exact h

mutual
theorem execAct_holds (hP : Plat Γ lang) : ∀ (a : Harel.Core.Action (TDm lang)), ActOk Γ a →
    HoldsP Γ (execAct ctx a)
  | .cond cl, h => by
    simp only [execAct]
    exact execClauses_holds hP cl h
  | .foreach arr item index body, h => by
    intro st hs
    simp only [execAct]
    have hf : Pres Γ (foreachItems ctx arr : Harel.Core.EM (TDm lang) (List TVal)) (fun _ => True) := by
      unfold foreachItems
      refine pres_bind Γ (Q := fun _ => True)
        (pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx arr) (fun _ _ _ _ => trivial)) fun v _ => ?_
      cases (TDm lang).items v with
      | ok vs => exact pres_pure Γ _ _ trivial
      | error e => exact pres_throw Γ _ _
    obtain ⟨h1, -⟩ := hf st hs
    rcases hr : Harel.Core.EM.run (foreachItems ctx arr) st with ⟨r, st'⟩
    rw [hr] at h1
    cases r with
    | error e => exact holds_raiseError Γ hP h1 e
    | ok vs =>
      exact foreachFold_holds Γ hP (execActs ctx body) (execActs_holds hP body h) item index vs
        (st', true, 0) h1
  | .raise e, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.raise e) h)
  | .log l e, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.log l e) h)
  | .assign l c, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.assign l c) h)
  | .script e, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.script e) h)
  | .send s, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.send s) h)
  | .cancel x, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.cancel x) h)
  | .foreign x, h => holds_runEM Γ hP (pres_evalAtomic Γ ctx hP (.foreign x) h)
theorem execActs_holds (hP : Plat Γ lang) : ∀ (as : List (Harel.Core.Action (TDm lang))),
    ActsOk Γ as → HoldsP Γ (execActs ctx as)
  | [], _ => by intro st hs; simp only [execActs]; exact hs
  | a :: as, h => by
    intro st hs
    simp only [execActs]
    have h1 := execAct_holds hP a h.1 st hs
    split
    · rename_i st' hr
      rw [hr] at h1
      exact execActs_holds hP as h.2 st' h1
    · rename_i st' hr
      rw [hr] at h1
      exact h1
theorem execClauses_holds (hP : Plat Γ lang) : ∀ (cl : List (Harel.Core.Clause (TDm lang))),
    ClausesOk Γ cl → HoldsP Γ (execClauses ctx cl)
  | [], _ => by intro st hs; simp only [execClauses]; exact hs
  | .mk none body :: cs, h => by
    simp only [execClauses]
    exact execActs_holds hP body h.1
  | .mk (some g) body :: cs, h => by
    intro st hs
    simp only [execClauses]
    obtain ⟨hs1, hs2, hs3⟩ := hs
    have hts : ∀ s', Suffix st.store s' → Holds Γ ({ st with store := s' } : ExState (TDm lang)) :=
      fun s' hsf => ⟨tapeOk_of_suffix Γ hsf hs1, hs2, hs3⟩
    have hsu := suffix_evalCond (lang := lang) st.store ctx g
    split
    · rename_i e s' hr
      rw [hr] at hsu
      exact holds_raiseError Γ hP (hts s' hsu) e
    · rename_i s' hr
      rw [hr] at hsu
      exact execActs_holds hP body h.1 _ (hts s' hsu)
    · rename_i s' hr
      rw [hr] at hsu
      exact execClauses_holds hP cs h.2 _ (hts s' hsu)
end

theorem pres_attempt {α : Type} {m : Harel.Core.EM (TDm lang) α} {Q : α → Prop}
    (hm : Pres Γ m Q) : Pres Γ (EM.attempt m) (fun _ => True) := by
  unfold EM.attempt
  exact pres_tryCatch Γ (pres_map Γ hm fun _ _ => trivial) fun e => pres_pure Γ _ _ trivial

theorem pres_freshInvokeId (s : String) :
    Pres Γ (freshInvokeId s : Harel.Core.EM (TDm lang) String) (fun _ => True) := by
  unfold freshInvokeId
  refine pres_bind Γ (Q := fun _ => True) (pres_getEx Γ) fun st _ => ?_
  refine pres_bind Γ (Q := fun _ => True) (pres_modifyEx Γ _ fun st hst => hst) fun _ _ => ?_
  exact pres_pure Γ _ _ trivial

theorem pres_evalIdSpec (fresh : Harel.Core.EM (TDm lang) String) (hf : Pres Γ fresh (fun _ => True))
    (x : IdSpec (TDm lang)) : Pres Γ (evalIdSpec ctx fresh x) (fun _ => True) := by
  cases x with
  | lit i => exact pres_pure Γ _ _ trivial
  | none =>
    unfold evalIdSpec
    refine pres_bind Γ (Q := fun _ => True) hf fun i _ => ?_
    exact pres_pure Γ _ _ trivial
  | loc l =>
    unfold evalIdSpec
    refine pres_bind Γ (Q := fun _ => True) hf fun i _ => ?_
    refine pres_bind Γ (Q := fun _ => True)
      (pres_dm Γ _ _ (fun s => suffix_assign s ctx l _) (fun _ _ _ _ => trivial)) fun _ _ => ?_
    exact pres_pure Γ _ _ trivial

theorem pres_evalInvoke (inv : Harel.Core.Invoke (TDm lang)) (s : String) :
    Pres Γ (evalInvoke ctx inv s) (fun _ => True) := by
  unfold evalInvoke
  refine pres_bind Γ (Q := fun _ => True)
    (pres_evalIdSpec Γ ctx _ (pres_freshInvokeId Γ s) inv.id) fun p _ => ?_
  refine pres_bind Γ (Q := fun _ => True) (pres_attempt Γ (pres_evalOpt Γ ctx inv.type)) fun type _ => ?_
  refine pres_bind Γ (Q := fun _ => True) (pres_attempt Γ (pres_evalOpt Γ ctx inv.src)) fun src _ => ?_
  refine pres_bind Γ (Q := fun _ => True) ?_ fun content _ => ?_
  · cases inv.content with
    | none => exact pres_attempt Γ (pres_pure Γ _ (fun _ => True) trivial)
    | some ct =>
      cases ct with
      | markup m => exact pres_attempt Γ (pres_pure Γ _ (fun _ => True) trivial)
      | expr e =>
        exact pres_attempt Γ (pres_map Γ (R := fun _ => True) (pres_evalContent Γ ctx (.expr e)) fun _ _ => trivial)
      | text t =>
        exact pres_attempt Γ (pres_map Γ (R := fun _ => True) (pres_evalContent Γ ctx (.text t)) fun _ _ => trivial)
  refine pres_bind Γ (Q := fun _ => True)
    (pres_attempt Γ (pres_evalPayload Γ ctx inv.namelist inv.params none)) fun data _ => ?_
  repeat' (first
    | exact pres_pure Γ _ _ trivial
    | exact pres_throw Γ _ _
    | split)

theorem pres_evalData (d : Harel.Core.DataDecl (TDm lang)) :
    Pres Γ (evalData ctx d) (fun _ => True) := by
  unfold evalData
  split
  · exact pres_map Γ (pres_dm Γ _ _ (fun s => suffix_evalExpr s ctx _) (fun _ _ _ _ => trivial))
      fun _ _ => trivial
  · exact pres_map Γ (R := fun _ => True) (pres_mono Γ (pres_evalContent Γ ctx _) fun _ _ => trivial)
      fun _ _ => trivial
  · exact pres_pure Γ _ _ trivial

theorem holds_runDeclare (hP : Plat Γ lang) (d : Harel.Core.DataDecl (TDm lang)) :
    HoldsD Γ (runDeclare ctx d) := by
  intro st hs
  unfold runDeclare
  split
  · exact holds_runEM Γ hP (pres_dm Γ _ _ (fun s => suffix_declare s _ _) (fun _ _ _ _ => trivial)) st hs
  · obtain ⟨h1, -⟩ := pres_evalData Γ ctx d st hs
    rcases hr : Harel.Core.EM.run (evalData ctx d) st with ⟨r, st'⟩
    rw [hr] at h1
    cases r with
    | error e => exact holds_raiseError Γ hP h1 e
    | ok v =>
      exact holds_runEM Γ hP (pres_dm Γ _ _ (fun s => suffix_declare s _ _) (fun _ _ _ _ => trivial)) st' h1

/-- The data of `done.state.<id>` the `<donedata>` can compute fits the event. -/
def DoneT (id : String) (dd : Option (Harel.Core.DoneData (TDm lang))) : Prop :=
  PayloadTyped Γ ("done.state." ++ id) .undefined ∧
    ∀ d, (match dd with | none => d = none | some x => PayT Γ [] x.params x.content d) →
      PayloadTyped Γ ("done.state." ++ id) (dataValue d)

theorem pres_evalDone (dd : Option (Harel.Core.DoneData (TDm lang))) :
    Pres Γ (evalDone ctx dd)
      (fun d => match dd with | none => d = none | some x => PayT Γ [] x.params x.content d) := by
  cases dd with
  | none => exact pres_pure Γ _ _ rfl
  | some x => exact pres_evalPayload Γ ctx [] x.params x.content

theorem holds_runDone (hP : Plat Γ lang) (id : String)
    (dd : Option (Harel.Core.DoneData (TDm lang))) (hd : DoneT Γ id dd) :
    HoldsD Γ (runDone ctx id dd) := by
  intro st hs
  unfold runDone
  obtain ⟨h1, h2⟩ := pres_evalDone Γ ctx dd st hs
  rcases hr : Harel.Core.EM.run (evalDone ctx dd) st with ⟨r, st'⟩
  rw [hr] at h1 h2
  dsimp only
  cases r with
  | error e =>
    exact holds_enqueue Γ (holds_raiseError Γ hP h1 e) hd.1
  | ok v => exact holds_enqueue Γ h1 (hd.2 v (by cases dd <;> exact h2 v rfl))

end eval

/-! ## The macrostep obligations -/

section preserves

open Harel.Core

/-- What the translated chart must satisfy for its macrosteps to keep events typed: every block
and transition body emits typed events, `done.state.<id>` events fit their `<donedata>`, and the
platform's own events are typed. -/
structure ChartTy (Γ : ChartTyping) (c : WFChart (TDm lang)) : Prop where
  plat : Plat Γ lang
  blocks : ∀ (s : Fin c.n), ∀ b ∈ c.blocks s, ActsOk Γ b
  body : ∀ (s : Fin c.n) (tr : Harel.Core.Transition (TDm lang)),
    tr ∈ (c.state s).transitions → ActsOk Γ tr.body
  done : ∀ (s p : Fin c.n), c.parent s = some p → DoneT Γ (c.state p).id (c.state s).donedata
  doneParallel : ∀ a : Fin c.n, PayloadTyped Γ ("done.state." ++ (c.state a).id) .undefined

variable {c : WFChart (TDm lang)}

theorem typing_holds_iff (ev : Option String) (st : ExState (TDm lang)) :
    st.Holds (Typing (lang := lang) Γ) ev ↔ Holds Γ st := Iff.rfl

/-- **The typing invariant is preserved by the obligations of a macrostep.** -/
theorem preserves_typing (h : ChartTy Γ c) :
    Preserves c (Typing (lang := lang) Γ) (EvTyped Γ) where
  forward := fun ev σ q f i e hI he => typing_forward Γ ev σ q f i e hI he
  uninvoke := fun ev σ q f i hI => typing_uninvoke Γ ev σ q f i hI
  raiseDone := fun ev σ q f a hI =>
    typing_raiseDone Γ (fun a => (c.state a).id) h.doneParallel ev σ q f a hI
  block := fun ev ctx s b st hb hs =>
    execActs_holds Γ ctx h.plat b (h.blocks s b hb) st hs
  body := fun ev ctx s tr st htr _ hs =>
    execActs_holds Γ ctx h.plat tr.body (h.body s tr htr) st hs
  cond := fun ev ctx s tr g st _ _ _ hs => by
    have hsu := suffix_evalCond (lang := lang) st.store ctx g
    obtain ⟨hs1, hs2, hs3⟩ := hs
    split
    · rename_i e s' hr
      rw [hr] at hsu
      exact holds_raiseError Γ h.plat (st := { st with store := s' })
        ⟨tapeOk_of_suffix Γ hsu hs1, hs2, hs3⟩ e
    · rename_i b s' hr
      rw [hr] at hsu
      exact ⟨tapeOk_of_suffix Γ hsu hs1, hs2, hs3⟩
  declare := fun ev ctx s d st _ hs => holds_runDeclare Γ ctx h.plat d st hs
  done := fun ev ctx s p st hp hs =>
    holds_runDone Γ ctx h.plat (c.state p).id (c.state s).donedata (h.done s p hp) st hs
  invoke := fun ev ctx s k inv st _ hs => by
    obtain ⟨h1, -⟩ := pres_evalInvoke Γ ctx inv (c.state s).id st hs
    split
    · rename_i id type src data content st' hr
      rw [hr] at h1
      exact holds_emit Γ h1 trivial
    · rename_i e st' hr
      rw [hr] at h1
      exact holds_raiseError Γ h.plat h1 e
  weaken := fun ev σ q f hI => typing_weaken Γ ev σ q f hI
  bind := fun ev σ q f e hI _ => typing_bind Γ ev σ q f e hI
  pop := fun ev σ e q f hI => typing_pop Γ ev σ e q f hI
  finish := fun ev ctx s st hs dd _ => by
    obtain ⟨h1, -⟩ := pres_evalDone Γ ctx (some dd) st hs
    split
    · rename_i v st' hr
      rw [hr] at h1
      exact h1
    · rename_i e st' hr
      rw [hr] at h1
      exact holds_raiseError Γ h.plat h1 e

/-- **Typed events of a macrostep.** From a snapshot whose tape and queued events are typed, a
macrostep on a typed event leaves a typed tape and queue, and emits only typed `send` and
`forward` effects. -/
theorem typed_macrostep (h : ChartTy Γ c) {s s' : Snapshot (TDm lang) c.n}
    {e : Harel.Core.Event TVal} {effs : List (Harel.Core.Effect TVal)}
    (hs : TapeOk Γ s.store) (hq : ∀ x ∈ s.internal, EvTyped Γ x) (he : EvTyped Γ e)
    (hm : Spec.Macrostep variant c s e s' effs) :
    TapeOk Γ s'.store ∧ (∀ x ∈ s'.internal, EvTyped Γ x) ∧ ∀ x ∈ effs, EffTyped Γ x := by
  obtain ⟨k, hk⟩ := hm
  exact Spec.macrostep_preserves (preserves_typing Γ h) ⟨hs, hq, fun x hx => by cases hx⟩ he hk

end preserves

end Vertep.Bridge
