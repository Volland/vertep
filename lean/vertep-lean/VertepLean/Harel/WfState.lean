import VertepLean.Harel.Wf
import VertepLean.Harel.WfExec

/-!
# Vertep's `WellFormed` gives hareL4's (task 2.2, layer 3)

The rules of one state.
-/

namespace Vertep

open Harel.Core

/-- What hareL4's `WellFormed` asks beyond Vertep's `WellFormed` (change `hareL4-rebase`, R8):
XML names, non-empty event names, foreign well-formed extensions, a non-empty `<if>`, and
exactly one history default whose targets are non-history states (siblings, for a shallow
history). The Rust validator checks these, except that it does not parse an element
extension's XML (`ExtOk` of an element extension is not checked there). -/
structure R8 (c : Chart) : Prop where
  stateName : ∀ s ∈ c.allStates, NCName s.id
  dataName : ∀ d ∈ c.allData, NCName d.id
  extChart : ∀ x ∈ c.extensions, ExtOk x
  extState : ∀ s ∈ c.allStates, ∀ x ∈ s.extensions, ExtOk x
  extData : ∀ d ∈ c.allData, ∀ x ∈ d.extensions, ExtOk x
  extTransition : ∀ s ∈ c.allStates, ∀ t ∈ s.transitions, ∀ x ∈ t.extensions, ExtOk x
  extInvoke : ∀ s ∈ c.allStates, ∀ v ∈ s.invokes, ∀ x ∈ v.extensions, ExtOk x
  extInitial : ∀ s ∈ c.allStates, ∀ i, s.initialElement = some i → ∀ x ∈ i.extensions, ExtOk x
  eventName : ∀ s ∈ c.allStates, ∀ t ∈ s.transitions, ∀ e ∈ t.events, e ≠ ""
  blockTransition : ∀ s ∈ c.allStates, ∀ t ∈ s.transitions, BlockR8 t.body
  blockEntry : ∀ s ∈ c.allStates, ∀ b ∈ s.onentry, BlockR8 b
  blockExit : ∀ s ∈ c.allStates, ∀ b ∈ s.onexit, BlockR8 b
  blockFinalize : ∀ s ∈ c.allStates, ∀ v ∈ s.invokes, BlockR8 v.finalize
  blockInitial : ∀ s ∈ c.allStates, ∀ i, s.initialElement = some i → BlockR8 i.transition.body
  historyDefault : ∀ s ∈ c.allStates, s.isHistory = true → s.transitions.length = 1
  historyTarget : ∀ r s, (r, s) ∈ c.parented → s.isHistory = true → ∀ t ∈ s.transitions,
    ∀ x ∈ t.targets, ∃ y ∈ c.allStates, y.id = x ∧ y.isHistory = false ∧
      (s.element = .history .shallow → ∃ q, r = some q ∧ y ∈ q.children)

end Vertep

namespace Vertep.Chart

open Harel.Core Vertep.Bridge

variable (c : Vertep.Chart)

theorem transitionOk (B : c.Basics) (hr : R8 c) {s : State} (hs : s ∈ c.allStates)
    {t : Vertep.Transition} (ht : t ∈ s.transitions) (hv : Vertep.TransitionOk c t) :
    Harel.Core.TransitionOk c.G (Bridge.transition (lang := c.datamodel) t) := by
  refine ⟨hr.eventName s hs t ht, targetsOk c B (fun x hx => hv.1 x hx) hv.2.1,
    Bridge.block_ok t.body hv.2.2 (hr.blockTransition s hs t ht), ?_⟩
  intro x hx
  simp only [Bridge.transition, List.mem_map] at hx
  obtain ⟨y, hy, rfl⟩ := hx
  exact hr.extTransition s hs t ht y hy

theorem desc_targets (B : c.Basics) {s : State} (hs : s ∈ c.allStates) {ts : List String}
    (h : ∀ x ∈ ts, x ∈ c.ids ∧ x ∈ s.descIds) :
    ∀ a ∈ ts.filterMap (nodeIdx c.G), isDesc c.G (c.gi s) a = true := by
  intro a ha
  obtain ⟨x, hx, e⟩ := List.mem_filterMap.mp ha
  obtain ⟨hxi, hxd⟩ := h x hx
  rw [ids_eq] at hxi
  obtain ⟨y, hy, rfl⟩ := List.mem_map.mp hxi
  rw [nodeIdx_state c B hy] at e
  cases e
  exact (isDesc_gi c B.nodup hs hy).mpr hxd

theorem state_kind (s : State) : (Bridge.state (lang := c.datamodel) s).kind = Bridge.kind s.element := by
  cases s; rfl

theorem state_children (s : State) :
    (Bridge.state (lang := c.datamodel) s).children = Bridge.states s.children := by
  cases s; rfl

theorem kind_isHistory (s : State) : (Bridge.kind s.element).isHistory = s.isHistory := by
  rcases s with ⟨id, g, el, rest⟩
  cases el with
  | history t => cases t <;> rfl
  | _ => rfl

theorem compound_shape {s : State} (h : s.kind = .compound) :
    s.element = .state ∧ s.children ≠ [] := by
  rcases s with ⟨id, g, el, ini, ie, cs, ts, en, ex, ds, vs, dd, xs⟩
  cases el with
  | state =>
    refine ⟨rfl, ?_⟩
    show cs ≠ []
    intro hc
    subst hc
    simp [Vertep.State.kind, Vertep.State.element, Vertep.State.children] at h
  | parallel => simp [Vertep.State.kind, Vertep.State.element] at h
  | final => simp [Vertep.State.kind, Vertep.State.element] at h
  | history t => simp [Vertep.State.kind, Vertep.State.element] at h

theorem state_initial (s : State) :
    (Bridge.state (lang := c.datamodel) s).initial = Bridge.initial s.initial s.initialElement := by
  cases s; rfl

theorem initialOk (B : c.Basics) (hr : R8 c) {s : State} (hs : s ∈ c.allStates)
    (v1 : (s.initial ≠ [] ∨ s.initialElement.isSome = true) → s.kind = .compound)
    (v3 : InitialTargetsOk c s s.initial)
    (v4 : ∀ i, s.initialElement = some i → i.transition.events = [] ∧ i.transition.cond = none ∧
      i.transition.targets ≠ [] ∧ InitialTargetsOk c s i.transition.targets ∧
      BlockOk i.transition.body) :
    ∀ ini ∈ (Bridge.state (lang := c.datamodel) s).initial.toList,
      (Bridge.state (lang := c.datamodel) s).kind = Kind.state ∧
      (Bridge.state (lang := c.datamodel) s).children ≠ [] ∧ TargetsOk c.G ini.targets ∧
      (∀ a ∈ ini.targets.filterMap (nodeIdx c.G), isDesc c.G (c.gi s) a = true) ∧
      (∀ x ∈ ini.extensions, x.wf = true) ∧ Action.okList ini.body = true := by
  intro ini hini
  rw [state_initial] at hini
  have shape : (s.initial ≠ [] ∨ s.initialElement.isSome = true) →
      (Bridge.state (lang := c.datamodel) s).kind = Kind.state ∧
      (Bridge.state (lang := c.datamodel) s).children ≠ [] := by
    intro h
    obtain ⟨h1, h2⟩ := compound_shape (v1 h)
    refine ⟨by rw [state_kind, h1]; rfl, ?_⟩
    rw [state_children, states_eq_map']
    intro h3
    exact h2 (List.map_eq_nil_iff.mp h3)
  unfold Bridge.initial at hini
  cases hie : s.initialElement with
  | some i =>
    rw [hie] at hini
    simp only [Option.toList_some, List.mem_singleton] at hini
    subst hini
    obtain ⟨_, _, _, hi4, hi5⟩ := v4 i hie
    refine ⟨(shape (Or.inr (by simp [hie]))).1, (shape (Or.inr (by simp [hie]))).2,
      targetsOk c B (fun x hx => (hi4.1 x hx).1) hi4.2, desc_targets c B hs hi4.1, ?_, ?_⟩
    · intro x hx
      simp only [Harel.Core.Initial.extensions, List.mem_map] at hx
      obtain ⟨y, hy, rfl⟩ := hx
      exact hr.extInitial s hs i hie y hy
    · exact Bridge.block_ok _ hi5 (hr.blockInitial s hs i hie)
  | none =>
    rw [hie] at hini
    by_cases he : s.initial.isEmpty = true
    · simp [he] at hini
    · simp only [he, Bool.false_eq_true, ite_false, Option.toList_some, List.mem_singleton] at hini
      subst hini
      have hne : s.initial ≠ [] := by simpa using he
      exact ⟨(shape (Or.inl hne)).1, (shape (Or.inl hne)).2,
        targetsOk c B (fun x hx => (v3.1 x hx).1) v3.2, desc_targets c B hs v3.1,
        fun x hx => by simp [Harel.Core.Initial.extensions] at hx, by
          simp [Harel.Core.Initial.body, Action.okList]⟩

theorem kindAt_gi_any (B : c.Basics) {y : State} (hy : y ∈ c.allStates) :
    kindAt c.G (c.gi y) = some (Bridge.kind y.element) := by
  have h1 := G_get_gi c hy B.nodup
  rw [List.getElem?_map] at h1
  unfold kindAt
  cases hg : c.G[c.gi y]? with
  | none => rw [hg] at h1; simp at h1
  | some nd =>
    rw [hg] at h1
    simp only [Option.map_some, Option.some.injEq] at h1
    simp only [Option.map_some, h1]
    rw [state_kind]

theorem parent_of_history (B : c.Basics) {r : Option State} {s : State}
    (hrs : (r, s) ∈ c.parented) (hh : s.isHistory = true) :
    ∃ q, r = some q ∧ q ∈ c.allStates ∧ s ∈ q.children := by
  rcases State.parentedList_mem none c.states r s hrs with ⟨h1, h2⟩ | ⟨u, hu, h1, h2⟩
  · have := B.not_root s h2
    simp [hh] at this
  · exact ⟨u, h1, hu, h2⟩

theorem historyDefaultOk (B : c.Basics) (hr : R8 c) {s q : State} (hs : s ∈ c.allStates)
    (hq : q ∈ c.allStates) (hsq : s ∈ q.children) (hrs : (some q, s) ∈ c.parented)
    (hh : s.isHistory = true) (hone : s.transitions.length = 1)
    (hdef : ∀ t, s.transitions.head? = some t → t.events = [] ∧ t.cond = none ∧
      t.targets ≠ [] ∧ ∀ q', some q = some q' → ∀ x ∈ t.targets, x ∈ c.ids → x ∈ q'.descIds)
    (deep : Bool) (hd : (deep = true ↔ s.element = .history .deep)) :
    HistoryDefaultOk c.G (c.gi s) deep (s.transitions.map (Bridge.transition (lang := c.datamodel))) := by
  obtain ⟨t0, ht0⟩ := List.length_eq_one_iff.mp hone
  rw [ht0]
  have hd0 := hdef t0 (by rw [ht0]; rfl)
  have hpar : parAt c.G (c.gi s) = some (c.gi q) := parAt_child c B hq hsq
  simp only [List.map_cons, List.map_nil, HistoryDefaultOk, Bridge.transition]
  refine ⟨hd0.1, hd0.2.1, hd0.2.2.1, ?_⟩
  intro a ha
  obtain ⟨x, hx, e⟩ := List.mem_filterMap.mp ha
  obtain ⟨y, hy, hyx, hyh, hsib⟩ := hr.historyTarget (some q) s hrs hh t0
    (by rw [ht0]; simp) x hx
  subst hyx
  rw [nodeIdx_state c B hy] at e
  cases e
  refine ⟨?_, ?_⟩
  · rw [kindAt_gi_any c B hy]
    simp [kind_isHistory, hyh]
  · by_cases hdp : deep = true
    · simp only [hdp, ite_true]
      refine ⟨c.gi q, by rw [hpar]; simp, ?_⟩
      have hyi : y.id ∈ c.ids := mem_ids_of_mem hy
      exact (isDesc_gi c B.nodup hq hy).mpr (hd0.2.2.2 q rfl y.id hx hyi)
    · have hdp' : deep = false := by simpa using hdp
      simp only [hdp', Bool.false_eq_true, ite_false]
      have hel : s.element = .history .shallow := by
        rcases s with ⟨id, g, el, rest⟩
        cases el with
        | history ty =>
          cases ty with
          | shallow => rfl
          | deep => exact absurd (hd.mpr rfl) hdp
        | _ => simp [Vertep.State.isHistory, Vertep.State.element] at hh
      obtain ⟨q', hq', hyq⟩ := hsib hel
      cases hq'
      rw [parAt_child c B hq hyq, hpar]

theorem historyOk (B : c.Basics) (hr : R8 c) {s : State} (hs : s ∈ c.allStates) {r : Option State}
    (hrs : (r, s) ∈ c.parented) (v6 : s.isHistory = true → Vertep.HistoryOk c r s) :
    Harel.Core.HistoryOk c.G (c.gi s) (Bridge.state (lang := c.datamodel) s) := by
  unfold Harel.Core.HistoryOk
  by_cases hh : s.isHistory = true
  · obtain ⟨q, rfl, hq, hsq⟩ := parent_of_history c B hrs hh
    obtain ⟨hlen, hdef, hch, hen, hex, hinv, hdata⟩ := v6 hh
    have hone := hr.historyDefault s hs hh
    have hpar : parAt c.G (c.gi s) = some (c.gi q) := parAt_child c B hq hsq
    rcases s with ⟨id, g, el, ini, ie, cs, ts, en, ex, ds, vs, dd, xs⟩
    cases el with
    | history ty =>
      simp only [Vertep.State.children, Vertep.State.onentry, Vertep.State.onexit,
        Vertep.State.data, List.isEmpty_iff] at hch hen hex hdata hinv
      subst hch hen hex hdata hinv
      cases ty <;> simp only [Bridge.state, Harel.Core.State.kind, Bridge.kind,
        Harel.Core.State.children, Harel.Core.State.onentry, Harel.Core.State.onexit,
        Harel.Core.State.data, Harel.Core.State.invokes, Bridge.states, List.map_nil]
      · refine ⟨by unfold gi; omega, by rw [hpar]; unfold gi; simp, trivial, trivial, trivial,
          trivial, trivial, ?_⟩
        exact historyDefaultOk c B hr hs hq hsq hrs hh hone hdef false
          ⟨fun h => by simp at h, fun h => by cases h⟩
      · refine ⟨by unfold gi; omega, by rw [hpar]; unfold gi; simp, trivial, trivial, trivial,
          trivial, trivial, ?_⟩
        exact historyDefaultOk c B hr hs hq hsq hrs hh hone hdef true
          ⟨fun _ => rfl, fun _ => rfl⟩
    | _ => simp [Vertep.State.isHistory, Vertep.State.element] at hh
  · have : s.isHistory = false := by simpa using hh
    rcases s with ⟨id, g, el, ini, ie, cs, ts, en, ex, ds, vs, dd, xs⟩
    cases el with
    | history ty => simp [Vertep.State.isHistory, Vertep.State.element] at this
    | _ => simp [Bridge.state, Harel.Core.State.kind, Bridge.kind]

theorem kind_eq_state {el : StateElement} (h : Bridge.kind el = Kind.state) : el = .state := by
  cases el with
  | history t => cases t <;> simp [Bridge.kind] at h
  | _ => first | rfl | simp [Bridge.kind] at h

theorem kind_eq_final {el : StateElement} (h : Bridge.kind el = Kind.final) : el = .final := by
  cases el with
  | history t => cases t <;> simp [Bridge.kind] at h
  | _ => first | rfl | simp [Bridge.kind] at h

theorem mem_allData_of_state {s : State} (hs : s ∈ c.allStates) {d : Data} (hd : d ∈ s.data) :
    d ∈ c.allData := by
  unfold Chart.allData
  exact List.mem_append_right _ (List.mem_flatMap.mpr ⟨s, hs, hd⟩)

theorem stateOk (B : c.Basics) (hw : Vertep.WellFormed c) (hr : R8 c) {s : State}
    (hs : s ∈ c.allStates) :
    Harel.Core.StateOk c.G (c.gi s) (Bridge.state (lang := c.datamodel) s) := by
  obtain ⟨r, hrs⟩ := parented_of_mem hs
  have hv := hw.2.2.2.2.2.2.2.2.1 (r, s) hrs
  simp only at hv
  obtain ⟨v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12⟩ := hv
  have hini := initialOk c B hr hs v1 v3 v4
  have hhist := historyOk c B hr hs hrs v6
  have hs' := hs
  rcases s with ⟨id, g, el, ini, ie, cs, ts, en, ex, ds, vs, dd, xs⟩
  unfold Harel.Core.StateOk
  simp only [Bridge.state, Harel.Core.State.id, Harel.Core.State.transitions,
    Harel.Core.State.onentry, Harel.Core.State.onexit, Harel.Core.State.extensions,
    Harel.Core.State.data, Harel.Core.State.invokes, Harel.Core.State.initial,
    Harel.Core.State.kind, Harel.Core.State.children, Harel.Core.State.donedata]
  refine ⟨fun _ => hr.stateName _ hs', ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro t ht
    obtain ⟨t0, ht0, rfl⟩ := List.mem_map.mp ht
    exact transitionOk c B hr hs' ht0 (v5 t0 ht0)
  · intro b hb
    obtain ⟨b0, hb0, rfl⟩ := List.mem_map.mp hb
    exact Bridge.block_ok b0 (v11 b0 (List.mem_append_left _ hb0)) (hr.blockEntry _ hs' b0 hb0)
  · intro b hb
    obtain ⟨b0, hb0, rfl⟩ := List.mem_map.mp hb
    exact Bridge.block_ok b0 (v11 b0 (List.mem_append_right _ hb0)) (hr.blockExit _ hs' b0 hb0)
  · intro x hx
    obtain ⟨y, hy, rfl⟩ := List.mem_map.mp hx
    exact hr.extState _ hs' y hy
  · intro d hd x hx
    obtain ⟨d0, hd0, rfl⟩ := List.mem_map.mp hd
    simp only [Bridge.data, List.mem_map] at hx
    obtain ⟨y, hy, rfl⟩ := hx
    exact hr.extData d0 (mem_allData_of_state c hs' hd0) y hy
  · intro i hi
    obtain ⟨v0, hv0, rfl⟩ := List.mem_map.mp hi
    refine ⟨Bridge.block_ok _ (v12 v0 hv0).2.2.2.2.2.2 (hr.blockFinalize _ hs' v0 hv0), ?_⟩
    intro x hx
    simp only [Bridge.invoke, List.mem_map] at hx
    obtain ⟨y, hy, rfl⟩ := hx
    exact hr.extInvoke _ hs' v0 hv0 y hy
  · exact hini
  · intro hk hne
    have hel := kind_eq_state hk
    subst hel
    have hcs : cs ≠ [] := fun h => hne (by subst h; rfl)
    have hcomp : (State.mk id g StateElement.state ini ie cs ts en ex ds vs dd xs).kind = .compound := by
      simp only [Vertep.State.kind, Vertep.State.element, Vertep.State.children]
      simp [hcs]
    have := v8 (Or.inr hcomp) hcs
    simp only [Vertep.State.children, List.any_eq_true, Bool.not_eq_true'] at this
    obtain ⟨ch, hch, hnh⟩ := this
    refine ⟨Bridge.state ch, ?_, ?_⟩
    · rw [states_eq_map']; exact List.mem_map_of_mem hch
    · have e : (Bridge.state (lang := c.datamodel) ch).kind.isHistory = false := by
        rw [state_kind, kind_isHistory]; simpa using hnh
      exact e
  · intro hk
    have hel := kind_eq_final hk
    subst hel
    obtain ⟨h1, h2, h3, _⟩ := v7 rfl
    simp only [Vertep.State.children, Vertep.State.transitions, Vertep.State.invokes,
      List.isEmpty_iff] at h1 h2 h3
    subst h1 h2 h3
    exact ⟨rfl, rfl, rfl⟩
  · intro hk
    cases hdd : dd with
    | none => rfl
    | some d =>
      have hel := v9 (by simp [Vertep.State.donedata, hdd])
      simp only [Vertep.State.element] at hel
      subst hel
      exact absurd rfl hk
  · exact hhist

end Vertep.Chart
