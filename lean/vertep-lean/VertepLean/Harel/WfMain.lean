import VertepLean.Harel.WfState

/-!
# Vertep's `WellFormed` gives hareL4's (task 2.2)

`Vertep.Chart.toHarel_wellFormed`: a chart that satisfies Vertep's `WellFormed` and the rules
hareL4 adds (`R8`) has a well-formed translation, so `toWFChart` never refuses it.
-/

namespace Vertep.Chart

open Harel.Core Vertep.Bridge

variable (c : Vertep.Chart)

theorem basics (hw : Vertep.WellFormed c) : c.Basics where
  nodup := hw.2.2.1
  nonempty := fun x hx => by
    rw [ids_eq] at hx
    obtain ⟨s, hs, rfl⟩ := List.mem_map.mp hx
    exact hw.2.1 s hs
  history_leaf := fun s hs hh => by
    obtain ⟨r, hr⟩ := parented_of_mem hs
    have := (hw.2.2.2.2.2.2.2.2.1 (r, s) hr).2.2.2.2.2.1 hh
    exact List.isEmpty_iff.mp this.2.2.1
  not_root := hw.2.2.2.2.2.1

theorem G_data : c.G.flatMap (fun nd => nd.state.data) =
    c.allData.map (Bridge.data (lang := c.datamodel)) := by
  have key : ∀ l : List State, l.flatMap (fun s => (Bridge.state (lang := c.datamodel) s).data) =
      (l.flatMap State.data).map Bridge.data := by
    intro l
    induction l with
    | nil => rfl
    | cons a l ih =>
      simp only [List.flatMap_cons, ih, List.map_append]
      congr 1
      cases a; rfl
  have h : c.G.flatMap (fun nd => nd.state.data) =
      (c.G.map Node.state).flatMap (fun s => s.data) := by
    rw [List.flatMap_map]
  rw [h, G_states]
  simp only [List.flatMap_cons, Chart.allData, List.map_append, List.flatMap_map]
  congr 1
  exact key c.allStates

theorem rootOk (B : c.Basics) (hw : Vertep.WellFormed c) (hr : R8 c) :
    Harel.Core.StateOk c.G 0 c.toHarel.root := by
  have hne : c.states ≠ [] := hw.1
  have hini : (∀ x ∈ c.initial, x ∈ c.ids) := hw.2.2.2.1
  have hts : TargetSetOk c c.initial := hw.2.2.2.2.1
  unfold Harel.Core.StateOk
  simp only [Chart.toHarel, Harel.Core.Chart.root, Harel.Core.State.id, Harel.Core.State.transitions,
    Harel.Core.State.onentry, Harel.Core.State.onexit, Harel.Core.State.extensions,
    Harel.Core.State.data, Harel.Core.State.invokes, Harel.Core.State.initial,
    Harel.Core.State.kind, Harel.Core.State.children, Harel.Core.State.donedata]
  refine ⟨fun h => absurd rfl h, by simp, by simp, by simp, ?_, ?_, by simp, ?_, ?_, by simp,
    by simp, by exact trivial⟩
  · intro x hx
    obtain ⟨y, hy, rfl⟩ := List.mem_map.mp hx
    exact hr.extChart y hy
  · intro d hd x hx
    obtain ⟨d0, hd0, rfl⟩ := List.mem_map.mp hd
    simp only [Bridge.data, List.mem_map] at hx
    obtain ⟨y, hy, rfl⟩ := hx
    exact hr.extData d0 (List.mem_append_left _ hd0) y hy
  · intro ini hini'
    by_cases he : c.initial.isEmpty = true
    · simp [he] at hini'
    · simp only [he, Bool.false_eq_true, ite_false, Option.toList_some, List.mem_singleton] at hini'
      subst hini'
      refine ⟨trivial, ?_, targetsOk c B hini hts, ?_, by simp [Harel.Core.Initial.extensions],
        by simp [Harel.Core.Initial.body, Action.okList]⟩
      · simpa [Bridge.states_eq_map'] using hne
      · intro a ha
        obtain ⟨x, hx, e⟩ := List.mem_filterMap.mp ha
        have hxi := hini x hx
        rw [ids_eq] at hxi
        obtain ⟨y, hy, rfl⟩ := List.mem_map.mp hxi
        rw [nodeIdx_state c B hy] at e
        cases e
        exact isDesc_root c hy
  · intro _ _
    obtain ⟨s0, hs0⟩ := List.exists_mem_of_ne_nil _ hne
    refine ⟨Bridge.state s0, ?_, ?_⟩
    · rw [states_eq_map']; exact List.mem_map_of_mem hs0
    · have e : (Bridge.state (lang := c.datamodel) s0).kind.isHistory = false := by
        rw [state_kind, kind_isHistory]; exact B.not_root s0 hs0
      exact e

-- @tg: verifies:: [[openspec:formal-model#hareL4 Bridge#Well-formedness carried over]]
theorem toHarel_wellFormed (hw : Vertep.WellFormed c) (hr : R8 c) :
    Harel.Core.WellFormed c.toHarel := by
  have B := basics c hw
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · simp only [Chart.toHarel]
    rw [states_eq_map']
    intro h
    exact hw.1 (List.map_eq_nil_iff.mp h)
  · show (c.G.tail.map (fun nd => nd.state.id)).Nodup
    rw [show c.G.tail = c.nodesF from rfl, nodesF_ids]
    exact B.nodup
  · show ∀ d ∈ c.G.flatMap (fun nd => nd.state.data), NCName d.id
    rw [G_data]
    intro d hd
    obtain ⟨d0, hd0, rfl⟩ := List.mem_map.mp hd
    exact hr.dataName d0 hd0
  · show ((c.G.flatMap (fun nd => nd.state.data)).map (fun d => d.id)).Nodup
    rw [G_data, List.map_map]
    simpa [Function.comp_def, Bridge.data] using hw.2.2.2.2.2.2.1
  · intro p hp
    obtain ⟨nd, k⟩ := p
    obtain ⟨hk, hnd⟩ := List.mem_zipIdx' hp
    unfold Harel.Core.NodeOk
    have e : (c.G.map Node.state)[k]? = some nd.state := by
      rw [List.getElem?_map, hnd, List.getElem?_eq_getElem hk]; rfl
    cases k with
    | zero =>
      rw [G_states, List.getElem?_cons_zero] at e
      have := Option.some.inj e
      rw [← this]
      exact rootOk c B hw hr
    | succ j =>
      rw [G_states, List.getElem?_cons_succ, List.getElem?_map] at e
      cases hSj : c.allStates[j]? with
      | none => rw [hSj] at e; simp at e
      | some s0 =>
        rw [hSj] at e
        have e' : Bridge.state (lang := c.datamodel) s0 = nd.state := Option.some.inj e
        obtain ⟨hj, hjs⟩ := List.getElem?_eq_some_iff.mp hSj
        have hix : c.ix s0 = j := by rw [← hjs]; exact ix_getElem c B hj
        have hs0 : s0 ∈ c.allStates := by rw [← hjs]; exact List.getElem_mem hj
        have := stateOk c B hw hr hs0
        rw [← e']
        have hg : c.gi s0 = j + 1 := by unfold gi; omega
        rw [hg] at this
        exact this

/-- The bridge refuses no chart that satisfies `WellFormed` and the rules hareL4 adds. -/
-- @tg: implements:: [[openspec:formal-model#hareL4 Bridge]]
theorem toWFChart_ok (hw : Vertep.WellFormed c) (hr : R8 c) :
    ∃ w, c.toWFChart = .ok w := by
  have h := toHarel_wellFormed c hw hr
  exact ⟨⟨c.toHarel, h⟩, by unfold Vertep.Chart.toWFChart; simp [h]⟩

end Vertep.Chart
