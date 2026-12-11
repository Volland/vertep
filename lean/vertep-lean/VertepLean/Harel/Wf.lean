import VertepLean.Harel.WfDict
import VertepLean.Harel.WfTree

/-!
# Vertep's `WellFormed` gives hareL4's (task 2.2, layer 2)

Positions of the translation's flattened tree against Vertep's tree.
-/

namespace Vertep.Chart

open Harel.Core Vertep.Bridge

variable (c : Vertep.Chart)

/-- The global index of a state in the translation's flattened tree: the root is 0. -/
def gi (s : State) : Nat := 1 + c.ix s

/-- The translation's flattened tree. -/
abbrev G : List (Node (Dm c)) := c.toHarel.nodes

theorem G_good : Good none 0 c.G := by
  unfold G Chart.nodes
  exact flat_good none 0 0 c.toHarel.root

theorem G_states : c.G.map Node.state = c.toHarel.root :: c.allStates.map (Bridge.state (lang := c.datamodel)) := by
  unfold G; rw [nodes_eq]; simp only [List.map_cons]; rw [nodesF_states]

theorem G_length : c.G.length = 1 + c.allStates.length := by
  have := congrArg List.length (G_states c)
  simp at this; omega

theorem szAt_G (k : Nat) :
    szAt c.G k = ((c.G.map Node.state)[k]?.map State.size).getD 0 := by
  unfold szAt
  by_cases hk : k < c.G.length
  · have hm := (G_good c).size (c.G[k]) (List.getElem_mem hk)
    simp [List.getElem?_eq_getElem hk, hm]
  · simp [List.getElem?_eq_none (by omega : c.G.length ≤ k)]

theorem getElem?_ix {s : State} (hs : s ∈ c.allStates) (hn : c.ids.Nodup) :
    c.allStates[c.ix s]? = some s := by
  have hl : c.ix s < c.allStates.length := ix_lt hs
  rw [List.getElem?_eq_getElem hl]
  congr 1
  have h1 : (c.allStates[c.ix s]).id = s.id := by
    have h0 : c.ix s < c.ids.length := by simpa [ids_eq] using hl
    have h3 : c.ids[c.ix s] = s.id := List.getElem_idxOf (xs := c.ids) (x := s.id) h0
    have h2 : (c.allStates[c.ix s]).id = c.ids[c.ix s] := by
      simp [ids_eq, List.getElem_map]
    rw [h2]; exact h3
  exact state_eq_of_id hn (List.getElem_mem hl) hs h1

theorem G_get_gi {s : State} (hs : s ∈ c.allStates) (hn : c.ids.Nodup) :
    (c.G.map Node.state)[c.gi s]? = some (Bridge.state (lang := c.datamodel) s) := by
  rw [G_states]
  unfold gi
  rw [show 1 + c.ix s = (c.ix s) + 1 by omega, List.getElem?_cons_succ, List.getElem?_map,
    getElem?_ix c hs hn]
  rfl

theorem szAt_G_state {s : State} (hs : s ∈ c.allStates) (hn : c.ids.Nodup) :
    szAt c.G (c.gi s) = s.flatten.length := by
  rw [szAt_G, G_get_gi c hs hn]
  simp [size_state]

theorem states_eq_map (cs : List Vertep.State) :
    Bridge.states (lang := c.datamodel) cs = cs.map (Bridge.state (lang := c.datamodel)) := by
  induction cs with
  | nil => rfl
  | cons a l ih => simp [Bridge.states, ih]

theorem isDesc_gi {x y : State} (hn : c.ids.Nodup) (hx : x ∈ c.allStates)
    (hy : y ∈ c.allStates) : isDesc c.G (c.gi x) (c.gi y) = true ↔ y.id ∈ x.descIds := by
  unfold isDesc
  rw [szAt_G_state c hx hn, mem_descIds_iff hn hx hy]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  unfold gi
  omega

theorem szAt_G_root : szAt c.G 0 = 1 + c.allStates.length := by
  rw [szAt_G, G_states]
  simp only [List.getElem?_cons_zero, Option.map_some, Option.getD_some]
  unfold Chart.toHarel Harel.Core.Chart.root
  simp only [Harel.Core.State.size]
  rw [size_states]
  rfl

theorem isDesc_root {y : State} (hy : y ∈ c.allStates) : isDesc c.G 0 (c.gi y) = true := by
  unfold isDesc
  rw [szAt_G_root]
  have := ix_lt hy
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  unfold gi
  omega

theorem not_isDesc_zero (a : Nat) : isDesc c.G a 0 = false := by
  simp [isDesc]

/-- What a well-formed chart's translation relies on throughout. -/
structure Basics : Prop where
  nodup : c.ids.Nodup
  nonempty : ∀ x ∈ c.ids, x ≠ ""
  history_leaf : ∀ s ∈ c.allStates, s.isHistory = true → s.children = []
  not_root : ∀ s ∈ c.states, s.isHistory = false

theorem G_ids : c.G.map (fun nd => nd.state.id) = "" :: c.ids := by
  unfold G; rw [nodes_eq]
  simp only [List.map_cons]
  rw [nodesF_ids]
  rfl

theorem findIdx?_beq {l : List String} {x : String} (h : x ∈ l) :
    l.findIdx? (· == x) = some (l.idxOf x) := by
  rw [List.findIdx?_eq_some_iff_findIdx_eq]
  exact ⟨List.idxOf_lt_length_of_mem h, rfl⟩

theorem nodeIdx_of_mem (B : c.Basics) {id : String} (h : id ∈ c.ids) :
    nodeIdx c.G id = some (1 + c.ids.idxOf id) := by
  unfold nodeIdx
  have : (fun nd : Node (Dm c) => nd.state.id == id) = ((· == id) ∘ fun nd => nd.state.id) := rfl
  rw [this, ← List.findIdx?_map, G_ids, List.findIdx?_cons]
  have hne : ("" == id) = false := beq_eq_false_iff_ne.mpr (Ne.symm (B.nonempty id h))
  rw [hne]
  simp only [Bool.false_eq_true, ite_false]
  rw [findIdx?_beq h]
  simp [Nat.add_comm]

theorem nodeIdx_state (B : c.Basics) {s : State} (hs : s ∈ c.allStates) :
    nodeIdx c.G s.id = some (c.gi s) := by
  rw [nodeIdx_of_mem c B (mem_ids_of_mem hs)]
  rfl

theorem lcaOf_eq (n : Nat) (P : Nat → Bool) (m : Nat) (hm : m < n) (hP : P m = true)
    (hmax : ∀ k < n, P k = true → k ≤ m) :
    ((List.range n).filter P).getLast? = some m := by
  have hmem : m ∈ (List.range n).filter P := by simp [hm, hP]
  have hsorted : ((List.range n).filter P).Pairwise (fun a b => a < b) :=
    List.pairwise_lt_range.filter P
  cases hl : ((List.range n).filter P).getLast? with
  | none =>
    rw [List.getLast?_eq_none_iff] at hl
    rw [hl] at hmem; simp at hmem
  | some y =>
    obtain ⟨ys, hys⟩ := List.getLast?_eq_some_iff.mp hl
    have hyin : y ∈ (List.range n).filter P := by rw [hys]; simp
    have hy : y ≤ m := by
      simp only [List.mem_filter, List.mem_range] at hyin
      exact hmax y hyin.1 hyin.2
    rw [hys] at hmem hsorted
    rw [List.pairwise_append] at hsorted
    simp only [List.mem_append, List.mem_singleton] at hmem
    rcases hmem with h | h
    · have := hsorted.2.2 m h y (by simp)
      omega
    · rw [h]
theorem ix_getElem (B : c.Basics) {j : Nat} (hj : j < c.allStates.length) :
    c.ix (c.allStates[j]) = j := by
  have hj' : j < c.ids.length := by simpa [ids_eq] using hj
  have := List.Nodup.idxOf_getElem B.nodup j hj'
  have h2 : c.ids[j] = (c.allStates[j]).id := by simp [ids_eq, List.getElem_map]
  unfold Chart.ix
  rw [← h2]; exact this

theorem kind_state {lang : String} {p : State} (h : p.kind = .parallel) :
    (Bridge.state (lang := lang) p).kind = Kind.parallel := by
  rcases p with ⟨id, g, el, ini, ie, cs, ts, en, ex, ds, vs, dd, xs⟩
  cases el with
  | state =>
    exfalso; revert h; simp only [Vertep.State.kind]
    by_cases hc : cs.isEmpty = true <;> simp [Vertep.State.children, Vertep.State.element, hc]
  | parallel => rfl
  | final => exfalso; revert h; simp [Vertep.State.kind, Vertep.State.element]
  | history t => exfalso; revert h; simp [Vertep.State.kind, Vertep.State.element]

theorem kindAt_gi (B : c.Basics) {p : State} (hp : p ∈ c.allStates) (h : p.kind = .parallel) :
    kindAt c.G (c.gi p) = some Kind.parallel := by
  have h1 := G_get_gi c hp B.nodup
  rw [List.getElem?_map] at h1
  unfold kindAt
  cases hg : c.G[c.gi p]? with
  | none => rw [hg] at h1; simp at h1
  | some nd =>
    rw [hg] at h1
    simp only [Option.map_some, Option.some.injEq] at h1
    simp only [Option.map_some, h1]
    rw [kind_state h]

theorem legal_pair (B : c.Basics) {s t a b : State} (hs : s ∈ c.allStates) (ht : t ∈ c.allStates)
    (hpa : PosOf c s a) (hpb : PosOf c t b) (hpair : PairOk c a b) :
    isDesc c.G (c.gi s) (c.gi t) = false ∧ isDesc c.G (c.gi t) (c.gi s) = false ∧
      ((lcaOf c.G (c.gi s) (c.gi t)).bind (kindAt c.G)) = some Kind.parallel := by
  obtain ⟨h1, h2, p, hp, hk, hsp, htp, hmax⟩ :=
    pair_legal B.nodup B.history_leaf hs ht hpa hpb hpair
  refine ⟨?_, ?_, ?_⟩
  · have := (not_congr (isDesc_gi c B.nodup hs ht)).mpr h1
    simpa using this
  · have := (not_congr (isDesc_gi c B.nodup ht hs)).mpr h2
    simpa using this
  · have hl : lcaOf c.G (c.gi s) (c.gi t) = some (c.gi p) := by
      unfold lcaOf
      apply lcaOf_eq
      · have := ix_lt hp
        rw [G_length]; unfold gi; omega
      · simp only [Bool.and_eq_true]
        exact ⟨(isDesc_gi c B.nodup hp hs).mpr hsp, (isDesc_gi c B.nodup hp ht).mpr htp⟩
      · intro k hk' hP
        rw [G_length] at hk'
        simp only [Bool.and_eq_true] at hP
        by_cases h0 : k = 0
        · unfold gi; omega
        · have hj : k - 1 < c.allStates.length := by omega
          have hq := List.getElem_mem hj
          have hix := ix_getElem c B hj
          have hk1 : k = c.gi (c.allStates[k - 1]) := by unfold gi; omega
          rw [hk1] at hP
          have := hmax _ hq ((isDesc_gi c B.nodup hq hs).mp hP.1) ((isDesc_gi c B.nodup hq ht).mp hP.2)
          rw [hk1]; unfold gi; omega
    rw [hl]
    exact kindAt_gi c B hp hk

theorem pairwise_pair {α : Type} {R : α → α → Prop} : ∀ {l : List α}, l.Pairwise R →
    ∀ {a b : α}, a ∈ l → b ∈ l → a ≠ b → R a b ∨ R b a
  | [], _, _, _, ha, _, _ => by simp at ha
  | x :: l, h, a, b, ha, hb, hab => by
    rw [List.pairwise_cons] at h
    simp only [List.mem_cons] at ha hb
    rcases ha with rfl | ha <;> rcases hb with rfl | hb
    · exact absurd rfl hab
    · exact Or.inl (h.1 b hb)
    · exact Or.inr (h.1 a ha)
    · exact pairwise_pair h.2 ha hb hab

theorem targetPosition_some (B : c.Basics) {s : State} (hs : s ∈ c.allStates) :
    ∃ a, targetPosition c s.id = some a := by
  unfold targetPosition
  rw [find_self B.nodup hs]
  simp only
  by_cases hh : s.isHistory = true
  · simp only [hh, ite_true]
    cases hp : c.parentOf s with
    | some a => exact ⟨a, rfl⟩
    | none =>
      have := B.not_root s (parentOf_none B.nodup hs hp)
      simp [hh] at this
  · simp only [hh]
    exact ⟨s, rfl⟩

theorem lcaOf_comm (a b : Nat) : lcaOf c.G a b = lcaOf c.G b a := by
  unfold lcaOf
  congr 1
  apply List.filter_congr
  intro k _
  exact Bool.and_comm _ _

/-- The pair rule on target ids gives hareL4's legal target sets. -/
theorem targetsOk (B : c.Basics) {ids : List String} (hr : ∀ x ∈ ids, x ∈ c.ids)
    (hts : TargetSetOk c ids) : TargetsOk c.G ids := by
  refine ⟨fun id hid => by rw [nodeIdx_of_mem c B (hr id hid)]; rfl, ?_⟩
  have hst : ∀ id ∈ ids, ∃ s ∈ c.allStates, s.id = id := fun id hid => by
    have := hr id hid
    rw [ids_eq] at this
    simpa using this
  have hpw := hts
  unfold TargetSetOk at hpw
  rw [List.pairwise_filterMap] at hpw
  intro a ha b hb
  obtain ⟨id1, h1, e1⟩ := List.mem_filterMap.mp ha
  obtain ⟨id2, h2, e2⟩ := List.mem_filterMap.mp hb
  obtain ⟨s, hs, rfl⟩ := hst id1 h1
  obtain ⟨t, ht, rfl⟩ := hst id2 h2
  rw [nodeIdx_state c B hs] at e1
  rw [nodeIdx_state c B ht] at e2
  cases e1; cases e2
  by_cases hst' : s.id = t.id
  · left; rw [state_eq_of_id B.nodup hs ht hst']
  · right
    obtain ⟨pa, hpa⟩ := targetPosition_some c B hs
    obtain ⟨pb, hpb⟩ := targetPosition_some c B ht
    rcases pairwise_pair hpw h1 h2 hst' with h | h
    · obtain ⟨x, y, z⟩ := legal_pair c B hs ht (posOf_of_targetPosition B.nodup hs hpa)
        (posOf_of_targetPosition B.nodup ht hpb) (h pa hpa pb hpb)
      exact ⟨x, y, z⟩
    · obtain ⟨x, y, z⟩ := legal_pair c B ht hs (posOf_of_targetPosition B.nodup ht hpb)
        (posOf_of_targetPosition B.nodup hs hpa) (h pb hpb pa hpa)
      exact ⟨y, x, by rw [lcaOf_comm]; exact z⟩

end Vertep.Chart

namespace Vertep.Bridge

open Harel.Core

variable {lang : String}

theorem states_eq_map' (cs : List Vertep.State) :
    states (lang := lang) cs = cs.map (state (lang := lang)) := by
  induction cs with
  | nil => rfl
  | cons a l ih => simp [states, ih]

mutual
theorem sub_state : ∀ (t u : Vertep.State), u ∈ t.flatten →
    Sub (state (lang := lang) u) (state (lang := lang) t)
  | .mk i g e ini ie cs ts en ex ds vs dd xs, u, h => by
    simp only [Vertep.State.flatten, List.mem_cons] at h
    rcases h with rfl | h
    · exact Sub.refl _
    · obtain ⟨c0, hc0, hs⟩ := sub_states cs u h
      refine Sub.child (c := state c0) ?_ hs
      simp only [state, Harel.Core.State.children_mk]
      rw [states_eq_map']
      exact List.mem_map_of_mem hc0
theorem sub_states : ∀ (cs : List Vertep.State) (u : Vertep.State),
    u ∈ Vertep.State.flattenList cs → ∃ c0 ∈ cs, Sub (state (lang := lang) u) (state c0)
  | [], u, h => by simp [Vertep.State.flattenList] at h
  | c :: cs, u, h => by
    simp only [Vertep.State.flattenList, List.mem_append] at h
    rcases h with h | h
    · exact ⟨c, by simp, sub_state c u h⟩
    · obtain ⟨c0, hc0, hs⟩ := sub_states cs u h
      exact ⟨c0, by simp [hc0], hs⟩
end

end Vertep.Bridge

namespace Vertep.Chart

open Harel.Core Vertep.Bridge

variable (c : Vertep.Chart)

theorem nodesF_idx (B : c.Basics) {j : Nat} (hj : j < c.nodesF.length) {s : State}
    (h : (c.nodesF[j]).state = Bridge.state (lang := c.datamodel) s) : j = c.ix s := by
  have hj' : j < c.ids.length := by rw [← nodesF_ids]; simpa using hj
  have h1 : c.ids[j] = s.id := by
    have : c.ids[j] = (c.nodesF[j]).state.id := by
      simp only [← nodesF_ids, List.getElem_map]
    rw [this, h, state_id]
  have := List.Nodup.idxOf_getElem B.nodup j hj'
  unfold Chart.ix
  rw [← h1]; exact this.symm

theorem parAt_G_succ (j : Nat) : parAt c.G (j + 1) = parAt c.nodesF j := by
  unfold G; rw [nodes_eq]; rfl

theorem parAt_nodesF {j : Nat} (hj : j < c.nodesF.length) :
    parAt c.nodesF j = (c.nodesF[j]).parent := by
  unfold parAt; simp [List.getElem?_eq_getElem hj]

theorem parAt_top (B : c.Basics) {s : State} (hs : s ∈ c.states) :
    parAt c.G (c.gi s) = some 0 := by
  obtain ⟨j, hj, h1, h2⟩ := flatList_roots (some 0) 1 1 (Bridge.states (lang := c.datamodel) c.states)
    (Bridge.state s) (by rw [states_eq_map']; exact List.mem_map_of_mem hs)
  have hj' : j < c.nodesF.length := hj
  have := nodesF_idx c B hj' h1
  unfold gi
  rw [show 1 + c.ix s = c.ix s + 1 by omega, parAt_G_succ, ← this, parAt_nodesF c hj']
  exact h2

theorem parAt_child (B : c.Basics) {u s : State} (hu : u ∈ c.allStates) (hs : s ∈ u.children) :
    parAt c.G (c.gi s) = some (c.gi u) := by
  obtain ⟨s0, hs0, hsub⟩ := sub_states (lang := c.datamodel) c.states u (by
    unfold Chart.allStates at hu; exact hu)
  obtain ⟨k, hk, h1, h2⟩ := flatList_occ (some 0) 1 1 (Bridge.states (lang := c.datamodel) c.states)
    (Bridge.state s0) (Bridge.state u) (by rw [states_eq_map']; exact List.mem_map_of_mem hs0) hsub
  have hchild : Bridge.state s ∈ (Bridge.state (lang := c.datamodel) u).children := by
    obtain ⟨id, g, el, ini, ie, cs, ts, en, ex, ds, vs, dd, xs⟩ := u
    simp only [Bridge.state, Harel.Core.State.children_mk]
    rw [states_eq_map']
    exact List.mem_map_of_mem hs
  obtain ⟨j, hj, h3, h4⟩ := h2 _ hchild
  have hk' : k < c.nodesF.length := hk
  have hj' : j < c.nodesF.length := hj
  have e1 := nodesF_idx c B hk' h1
  have e2 := nodesF_idx c B hj' h3
  unfold gi
  rw [show 1 + c.ix s = c.ix s + 1 by omega, parAt_G_succ, ← e2, parAt_nodesF c hj']
  have h4' : c.nodesF[j].parent = some (1 + k) := h4
  rw [h4', e1]

end Vertep.Chart
