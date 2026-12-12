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

/-! ## The states of the translated chart -/

theorem states_eq_map : ∀ (cs : List Vertep.State), states (lang := lang) cs = cs.map state
  | [] => rfl
  | c :: cs => by simp only [states, List.map_cons, states_eq_map cs]

theorem children_state (u : Vertep.State) :
    (state (lang := lang) u).children = u.children.map state := by
  cases u with
  | mk i g e ini ie cs ts en ex ds vs dd xs =>
    simp only [state, Harel.Core.State.children, states_eq_map]
    rfl

mutual
theorem preorder_origin : ∀ (u : Vertep.State) (hs : Harel.Core.State (Harel.Tape.Tape lang)),
    hs ∈ (state (lang := lang) u).preorder → ∃ x ∈ u.flatten, hs = state x
  | .mk i g e ini ie cs ts en ex ds vs dd xs, hs, h => by
    simp only [state, Harel.Core.State.preorder, List.mem_cons] at h
    rcases h with rfl | h
    · exact ⟨.mk i g e ini ie cs ts en ex ds vs dd xs, by simp [Vertep.State.flatten], rfl⟩
    · obtain ⟨x, hx, rfl⟩ := preorderList_origin cs hs h
      exact ⟨x, by simp [Vertep.State.flatten, hx], rfl⟩
theorem preorderList_origin : ∀ (cs : List Vertep.State) (hs : Harel.Core.State (Harel.Tape.Tape lang)),
    hs ∈ Harel.Core.State.preorderList (states (lang := lang) cs) →
      ∃ x ∈ Vertep.State.flattenList cs, hs = state x
  | [], hs, h => by simp [states, Harel.Core.State.preorderList] at h
  | u :: cs, hs, h => by
    simp only [states, Harel.Core.State.preorderList, List.mem_append] at h
    rcases h with h | h
    · obtain ⟨x, hx, rfl⟩ := preorder_origin u hs h
      exact ⟨x, by simp [Vertep.State.flattenList, hx], rfl⟩
    · obtain ⟨x, hx, rfl⟩ := preorderList_origin cs hs h
      exact ⟨x, by simp [Vertep.State.flattenList, hx], rfl⟩
end

theorem mem_children_state {v u : Vertep.State} (h : u ∈ v.children) :
    state (lang := lang) u ∈ (state (lang := lang) v).children := by
  rw [children_state]
  exact List.mem_map.mpr ⟨u, h, rfl⟩

mutual
theorem sub_tstate : ∀ (v u : Vertep.State), u ∈ v.flatten →
    Harel.Core.Sub (state (lang := lang) u) (state (lang := lang) v)
  | .mk i g e ini ie cs ts en ex ds vs dd xs, u, h => by
    simp only [Vertep.State.flatten, List.mem_cons] at h
    rcases h with rfl | h
    · exact .refl _
    · obtain ⟨ch, hch, hu⟩ := sub_tstateList cs u h
      exact .child (mem_children_state (v := .mk i g e ini ie cs ts en ex ds vs dd xs) hch) hu
theorem sub_tstateList : ∀ (cs : List Vertep.State) (u : Vertep.State),
    u ∈ Vertep.State.flattenList cs → ∃ ch ∈ cs,
      Harel.Core.Sub (state (lang := lang) u) (state (lang := lang) ch)
  | [], u, h => by simp [Vertep.State.flattenList] at h
  | x :: cs, u, h => by
    simp only [Vertep.State.flattenList, List.mem_append] at h
    rcases h with h | h
    · exact ⟨x, List.mem_cons_self .., sub_tstate x u h⟩
    · obtain ⟨ch, hch, hu⟩ := sub_tstateList cs u h
      exact ⟨ch, List.mem_cons_of_mem _ hch, hu⟩
end

theorem toWFChart_val {c : Vertep.Chart} {w : WFChart (Dm c)} (hw : c.toWFChart = .ok w) :
    w.1 = c.toHarel := by
  unfold Vertep.Chart.toWFChart at hw
  split at hw
  · cases hw; rfl
  · cases hw

theorem sub_root {c : Vertep.Chart} {u : Vertep.State} (hu : u ∈ c.allStates) :
    Harel.Core.Sub (state (lang := c.datamodel) u) (c.toHarel).root := by
  obtain ⟨top, htop, hsub⟩ := sub_tstateList (lang := c.datamodel) c.states u hu
  refine .child ?_ hsub
  show state top ∈ (c.toHarel).states
  simp only [Vertep.Chart.toHarel, states_eq_map]
  exact List.mem_map.mpr ⟨top, htop, rfl⟩

/-- Every state of the translated chart is its root or the translation of a state of the chart. -/
theorem state_origin {c : Vertep.Chart} {w : WFChart (Dm c)} (hw : c.toWFChart = .ok w)
    (i : Fin w.n) :
    w.state i = (c.toHarel).root ∨ ∃ u ∈ c.allStates, w.state i = state (lang := c.datamodel) u := by
  have hmem : w.state i ∈ w.1.root.preorder := by
    rw [← Harel.Core.flat_states none 0 0 w.1.root]
    exact List.mem_map.mpr ⟨w.node i, List.getElem_mem _, rfl⟩
  rw [toWFChart_val hw] at hmem
  change w.state i ∈ (c.toHarel).root.preorder at hmem
  simp only [Harel.Core.Chart.root, Harel.Core.State.preorder, List.mem_cons] at hmem
  rcases hmem with h | h
  · exact .inl h
  · right
    have : w.state i ∈ Harel.Core.State.preorderList (states (lang := c.datamodel) c.states) := by
      simpa [Vertep.Chart.toHarel] using h
    obtain ⟨x, hx, hs⟩ := preorderList_origin c.states _ this
    exact ⟨x, hx, hs⟩

end Vertep.Bridge
