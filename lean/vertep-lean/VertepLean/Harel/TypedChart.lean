import VertepLean.Harel.Typed
import VertepLean.WellFormed

/-!
# Typed events through hareL4: from the checker's facts to `ChartTy`

Task 3.3b of change `hareL4-rebase`. The checks of vertep's chart checker, stated over the
vertep chart (`Vertep.Typed.BlockOk`, `DoneRes`, `PayOk`), give the obligations `ChartTy` of
`Harel/Typed.lean` for the translated chart. This file bridges one payload shape at a time.
-/

namespace Vertep.Bridge

open Harel.Core Harel.Tape

variable (Γ : Vertep.Typed.ChartTyping) {lang : String}

theorem tfields_append : ∀ (a b : List (String × TVal)),
    tfieldsToFields (a ++ b) = tfieldsToFields a ++ tfieldsToFields b
  | [], b => rfl
  | (k, v) :: a, b => by simp only [List.cons_append, tfieldsToFields, tfields_append a b]

theorem entries_append : ∀ (a : List (String × Option Vertep.Expr)) (x : List (String × Vertep.Value))
    (b : List (String × Option Vertep.Expr)) (y : List (String × Vertep.Value)),
    Vertep.Typed.EntriesTyped Γ a x → Vertep.Typed.EntriesTyped Γ b y →
      Vertep.Typed.EntriesTyped Γ (a ++ b) (x ++ y)
  | [], [], b, y, _, h => h
  | [], _ :: _, _, _, h, _ => by cases h
  | _ :: _, [], _, _, h, _ => by cases h
  | (k, src) :: a, (k', v) :: x, b, y, ⟨h1, h2, h3⟩, hb =>
    ⟨h1, h2, entries_append a x b y h3 hb⟩

theorem entries_names : ∀ (names : List String) (nl : List (String × TVal)),
    All2 (fun l (kv : String × TVal) => kv.1 = l ∧
      Vertep.Typed.ValTyped Γ (Γ.expr l) (tvalToValue kv.2)) names nl →
    Vertep.Typed.EntriesTyped Γ (names.map fun n => (n, some n)) (tfieldsToFields nl)
  | [], [], _ => trivial
  | [], _ :: _, h => by cases h
  | _ :: _, [], h => by cases h
  | l :: names, (k, v) :: nl, h => by
    cases h with
    | cons hq h' => exact ⟨hq.1, hq.2, entries_names names nl h'⟩

/-- The entry sources of a `<param>` list: its `expr`, else its `location`, else none. -/
theorem entries_params : ∀ (ps : List Vertep.Param) (pv : List (String × TVal)),
    Vertep.ParamsOk ps → All2 (ParamVal (lang := lang) Γ) (ps.map (param (lang := lang))) pv →
    Vertep.Typed.EntriesTyped Γ
      (ps.map fun p => (p.name, match p.expr, p.location with
        | some x, _ => some x
        | none, some l => some l
        | none, none => none)) (tfieldsToFields pv)
  | [], [], _, _ => trivial
  | [], _ :: _, _, h => by cases h
  | _ :: _, [], _, h => by cases h
  | p :: ps, (k, v) :: pv, hok, h => by
    cases h with
    | cons hq h' =>
      have hp := hok p (List.mem_cons_self ..)
      have hrest := entries_params ps pv (fun q hq' => hok q (List.mem_cons_of_mem _ hq')) h'
      refine ⟨hq.1, ?_, hrest⟩
      obtain ⟨nm, e1, e2⟩ := p
      cases e1 <;> cases e2 <;> simp_all [param, ParamVal]

/-- The payloads the translated `<send>` can compute are payloads of the vertep element. -/
theorem payloadRes_of_payT {names : List String} {ps : List Vertep.Param}
    {c : Option Vertep.Content} (hps : Vertep.ParamsOk ps)
    (hex : c.isSome = true → names = [] ∧ ps = []) {d : Option TVal}
    (h : PayT (lang := lang) Γ names (ps.map param)
      ((c.filter (fun x => !emptyContent x)).map content) d) :
    Vertep.Typed.PayloadRes Γ names ps c (dataValue d) := by
  cases c with
  | none =>
    simp only [Option.filter, Option.map] at h
    rcases h with ⟨h1, h2, rfl⟩ | ⟨hne, nl, pv, hn, hp, rfl⟩
    · simp only [List.isEmpty_map] at h2
      simp [Vertep.Typed.PayloadRes, dataValue, h1, h2]
    · simp only [List.isEmpty_map] at hne
      simp only [Vertep.Typed.PayloadRes, dataValue, tvalToValue]
      have hne' : ¬(names.isEmpty && ps.isEmpty) = true := by
        intro hh; exact hne (by simpa [Bool.and_eq_true] using hh)
      simp only [hne']
      refine ⟨tfieldsToFields (nl ++ pv), ?_, ?_⟩
      · rw [tfields_append]
      · rw [tfields_append]
        unfold Vertep.Typed.entrySrcs
        exact entries_append Γ _ _ _ _ (entries_names Γ names nl hn) (entries_params Γ ps pv hps hp)
  | some c0 =>
    obtain ⟨e0, b0⟩ := c0
    by_cases hem : emptyContent ⟨e0, b0⟩ = true
    · simp only [Option.filter, hem, Bool.not_true, Option.map] at h
      have hx := hex rfl
      rcases h with ⟨h1, h2, rfl⟩ | ⟨hne, _⟩
      · cases e0 <;> cases b0 <;> simp_all [emptyContent, Vertep.Typed.PayloadRes, dataValue]
      · exfalso; apply hne; simp [hx.1, hx.2]
    · simp only [Option.filter, hem, Bool.not_false, Option.map] at h
      obtain ⟨v, rfl, hv⟩ := h
      cases e0 with
      | some x => simpa [Vertep.Typed.PayloadRes, dataValue, content, contentWith, ContentVal] using hv
      | none =>
        cases b0 with
        | none => simp [emptyContent] at hem
        | some b => simpa [Vertep.Typed.PayloadRes, dataValue, content, contentWith, ContentVal] using hv

/-- The checks of a vertep `<send>` give those of its translation. -/
theorem sendT_of (s : Vertep.Send) (xs : List Vertep.Extension)
    (h : Vertep.Typed.SendOk Γ s) (hw : Vertep.SendOk s) :
    SendT (lang := lang) Γ (send s xs) := by
  intro ev d hl hn hd
  have hex : s.content.isSome = true → s.namelist = [] ∧ s.params = [] := by
    intro hc
    have := hw.2.2.2.2.2.1
    constructor
    · cases hn : s.namelist with
      | nil => rfl
      | cons x xs' => exact absurd ⟨hc, Or.inr (by simp [hn])⟩ this
    · cases hp : s.params with
      | nil => rfl
      | cons x xs' => exact absurd ⟨hc, Or.inl (by simp [hp])⟩ this
  have hpay := payloadRes_of_payT Γ hw.2.2.2.2.2.2 hex (d := d) hd
  refine h.1 ev ?_ ?_ (dataValue d) hpay
  · intro m hm
    exact hl m (by simp [send, litOrExpr, hm])
  · intro h1 h2
    exact hn (by simp [send, litOrExpr, h1, h2])

mutual
theorem actsOk_block : ∀ (b : List Vertep.Exec), Vertep.Typed.BlockOk Γ b → Vertep.BlockOk b →
    ActsOk (lang := lang) Γ (block b)
  | [], _, _ => by simp only [block, ActsOk]
  | .mk (.script ⟨x, none⟩) xs :: es, h, hw => by
    simp only [block]
    exact actsOk_block es h.2 hw.2
  | .mk (.raise e) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.send s) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.cancel a b) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.log a b) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.assign a b c) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.script ⟨x, some y⟩) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.if_ bs) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.foreach a i x body) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
  | .mk (.extension x) xs :: es, h, hw => by
    simp only [block, ActsOk]
    exact ⟨actOk_exec _ h.1 hw.1, actsOk_block es h.2 hw.2⟩
theorem actOk_exec : ∀ (e : Vertep.Exec), Vertep.Typed.ExecOk Γ e → Vertep.ExecOk e →
    ActOk (lang := lang) Γ (exec e)
  | .mk k xs, h, hw => by
    cases k with
    | raise ev => exact h
    | send s => exact sendT_of Γ s xs h hw
    | cancel a b => trivial
    | log a b => trivial
    | assign a b c => trivial
    | script s => trivial
    | extension x => trivial
    | if_ bs => exact clausesOk_branches bs h hw.2.2
    | foreach a i x body => exact actsOk_block body h.2.2 hw.2
theorem clausesOk_branches : ∀ (bs : List (Option Vertep.Expr × List Vertep.Exec)),
    Vertep.Typed.BranchesOk Γ bs → Vertep.BranchesOk bs → ClausesOk (lang := lang) Γ (branches bs)
  | [], _, _ => by simp only [branches, ClausesOk]
  | (g, b) :: bs, h, hw => by
    simp only [branches, ClausesOk]
    exact ⟨actsOk_block b h.1 hw.1, clausesOk_branches bs h.2 hw.2⟩
end

end Vertep.Bridge
