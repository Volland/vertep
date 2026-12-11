import VertepLean.WellFormed

/-!
# Vertep's state tree by position (task 2.2, layer 1)

Facts about `allStates`, `descIds` and `parented` that the proof that Vertep's `WellFormed`
gives hareL4's needs: with unique ids, a state's descendants are the states that follow it in
document order for as long as its own subtree lasts, and its parent is the state whose
children list it is in.
-/

namespace Vertep

/-! ## A subtree is a slice of its ancestor's preorder -/

mutual
theorem State.mem_flatten_slice : ∀ (t s : State), s ∈ t.flatten →
    ∃ pre post, t.flatten = pre ++ s.flatten ++ post
  | .mk i g e ini ie cs ts en ex ds vs dd xs, s, h => by
    simp only [State.flatten, List.mem_cons] at h
    rcases h with rfl | h
    · exact ⟨[], [], by simp⟩
    · obtain ⟨pre, post, hp⟩ := State.mem_flattenList_slice cs s h
      exact ⟨.mk i g e ini ie cs ts en ex ds vs dd xs :: pre, post, by simp [State.flatten, hp]⟩
theorem State.mem_flattenList_slice : ∀ (cs : List State) (s : State), s ∈ State.flattenList cs →
    ∃ pre post, State.flattenList cs = pre ++ s.flatten ++ post
  | [], s, h => by simp [State.flattenList] at h
  | c :: cs, s, h => by
    simp only [State.flattenList, List.mem_append] at h
    rcases h with h | h
    · obtain ⟨pre, post, hp⟩ := State.mem_flatten_slice c s h
      exact ⟨pre, post ++ State.flattenList cs, by simp [State.flattenList, hp]⟩
    · obtain ⟨pre, post, hp⟩ := State.mem_flattenList_slice cs s h
      exact ⟨c.flatten ++ pre, post, by simp [State.flattenList, hp]⟩
end

theorem State.flatten_eq (s : State) : s.flatten = s :: State.flattenList s.children := by
  cases s; rfl

theorem State.descIds_eq (s : State) : s.id :: s.descIds = s.flatten.map State.id := by
  rw [State.flatten_eq]; simp [State.descIds]

/-! ## Parents -/

mutual
theorem State.parented_snd : ∀ (q : Option State) (t : State),
    (State.parented q t).map (·.2) = t.flatten
  | q, .mk i g e ini ie cs ts en ex ds vs dd xs => by
    simp only [State.parented, List.map_cons, State.flatten]
    rw [State.parentedList_snd]
theorem State.parentedList_snd : ∀ (q : Option State) (cs : List State),
    (State.parentedList q cs).map (·.2) = State.flattenList cs
  | q, [] => by simp [State.parentedList, State.flattenList]
  | q, c :: cs => by
    simp only [State.parentedList, List.map_append, State.flattenList]
    rw [State.parented_snd, State.parentedList_snd]
end

mutual
/-- A pair of `parented`: a top-level state of the list, or a child of a state of the list. -/
theorem State.parented_mem : ∀ (q : Option State) (t : State) (r : Option State) (s : State),
    (r, s) ∈ State.parented q t → (r = q ∧ s = t) ∨ ∃ u ∈ t.flatten, r = some u ∧ s ∈ u.children
  | q, .mk i g e ini ie cs ts en ex ds vs dd xs, r, s, h => by
    simp only [State.parented, List.mem_cons, Prod.mk.injEq] at h
    rcases h with ⟨h1, h2⟩ | h
    · exact Or.inl ⟨h1, h2⟩
    · right
      rcases State.parentedList_mem (some (.mk i g e ini ie cs ts en ex ds vs dd xs)) cs r s h with
        ⟨h1, h2⟩ | ⟨u, hu, h1, h2⟩
      · exact ⟨.mk i g e ini ie cs ts en ex ds vs dd xs, by simp [State.flatten], h1,
          by simpa [State.children] using h2⟩
      · exact ⟨u, by simp [State.flatten, hu], h1, h2⟩
theorem State.parentedList_mem : ∀ (q : Option State) (cs : List State) (r : Option State)
    (s : State), (r, s) ∈ State.parentedList q cs →
    (r = q ∧ s ∈ cs) ∨ ∃ u ∈ State.flattenList cs, r = some u ∧ s ∈ u.children
  | q, [], r, s, h => by simp [State.parentedList] at h
  | q, c :: cs, r, s, h => by
    simp only [State.parentedList, List.mem_append] at h
    rcases h with h | h
    · rcases State.parented_mem q c r s h with ⟨h1, h2⟩ | ⟨u, hu, h1, h2⟩
      · exact Or.inl ⟨h1, by simp [h2]⟩
      · exact Or.inr ⟨u, by simp [State.flattenList, hu], h1, h2⟩
    · rcases State.parentedList_mem q cs r s h with ⟨h1, h2⟩ | ⟨u, hu, h1, h2⟩
      · exact Or.inl ⟨h1, by simp [h2]⟩
      · exact Or.inr ⟨u, by simp [State.flattenList, hu], h1, h2⟩
end

mutual
theorem State.parented_of_child : ∀ (q : Option State) (t u s : State),
    u ∈ t.flatten → s ∈ u.children → (some u, s) ∈ State.parented q t
  | q, .mk i g e ini ie cs ts en ex ds vs dd xs, u, s, hu, hs => by
    simp only [State.flatten, List.mem_cons] at hu
    simp only [State.parented, List.mem_cons]
    right
    rcases hu with rfl | hu
    · apply State.parentedList_of_top
      simpa [State.children] using hs
    · exact State.parentedList_of_child _ cs u s hu hs
theorem State.parentedList_of_child : ∀ (q : Option State) (cs : List State) (u s : State),
    u ∈ State.flattenList cs → s ∈ u.children → (some u, s) ∈ State.parentedList q cs
  | q, [], u, s, hu, hs => by simp [State.flattenList] at hu
  | q, c :: cs, u, s, hu, hs => by
    simp only [State.flattenList, List.mem_append] at hu
    simp only [State.parentedList, List.mem_append]
    rcases hu with hu | hu
    · exact Or.inl (State.parented_of_child q c u s hu hs)
    · exact Or.inr (State.parentedList_of_child q cs u s hu hs)
/-- A state of the list is paired with the list's parent. -/
theorem State.parentedList_of_top : ∀ (q : Option State) (cs : List State) (s : State),
    s ∈ cs → (q, s) ∈ State.parentedList q cs
  | q, [], s, h => by simp at h
  | q, c :: cs, s, h => by
    simp only [State.parentedList, List.mem_append]
    rcases List.mem_cons.mp h with rfl | h
    · left; cases s; simp [State.parented]
    · exact Or.inr (State.parentedList_of_top q cs s h)
end

/-! ## Positions among unique ids -/

theorem seg_idx {α : Type} [DecidableEq α] (A D B : List α) (a y : α)
    (hn : (A ++ a :: D ++ B).Nodup) (hy : y ∈ A ++ a :: D ++ B) :
    y ∈ D ↔ A.length < (A ++ a :: D ++ B).idxOf y ∧
      (A ++ a :: D ++ B).idxOf y < A.length + 1 + D.length := by
  have hn' := hn
  simp only [List.nodup_append, List.nodup_cons, List.mem_append, List.mem_cons] at hn'
  obtain ⟨⟨hA, ⟨haD, hD⟩, hAaD⟩, hB, hAB⟩ := hn'
  rw [List.idxOf_append]
  by_cases h1 : y ∈ A ++ a :: D
  · simp only [h1, ite_true]
    rw [List.idxOf_append]
    by_cases h2 : y ∈ A
    · simp only [h2, ite_true]
      have := List.idxOf_lt_length_of_mem h2
      have hyD : y ∉ D := fun h => hAaD y h2 y (Or.inr h) rfl
      simp only [hyD, false_iff]; omega
    · simp only [h2, ite_false]
      by_cases h3 : y = a
      · subst h3
        simp [haD]
      · have h4 : y ∈ D := by
          simp only [List.mem_append, List.mem_cons] at h1
          rcases h1 with h | h | h
          · exact absurd h h2
          · exact absurd h h3
          · exact h
        have h5 : (a :: D).idxOf y = D.idxOf y + 1 := by
          rw [List.idxOf_cons]; simp [beq_iff_eq, Ne.symm h3]
        have := List.idxOf_lt_length_of_mem h4
        simp only [h4, true_iff, h5]; omega
  · simp only [h1, ite_false]
    have hyB : y ∈ B := by
      simp only [List.mem_append, List.mem_cons] at h1 hy
      rcases hy with h | h
      · exact absurd h (by simpa using h1)
      · exact h
    have hyD : y ∉ D := fun h => h1 (by simp [h])
    simp only [hyD, false_iff]
    simp only [List.length_append, List.length_cons]
    omega

theorem map_inj_on {α β : Type} (f : α → β) : ∀ {l : List α}, (l.map f).Nodup → ∀ {x y : α},
    x ∈ l → y ∈ l → f x = f y → x = y
  | [], _, _, _, hx, _, _ => by simp at hx
  | a :: l, h, x, y, hx, hy, e => by
    simp only [List.map_cons, List.nodup_cons, List.mem_map] at h
    simp only [List.mem_cons] at hx hy
    rcases hx with rfl | hx <;> rcases hy with rfl | hy
    · rfl
    · exact absurd ⟨y, hy, e.symm⟩ h.1
    · exact absurd ⟨x, hx, e⟩ h.1
    · exact map_inj_on f (l := l) (by simpa using h.2) hx hy e

namespace Chart

/-- The position of a state among `ids` (its index in document order). -/
def ix (c : Chart) (s : State) : Nat := c.ids.idxOf s.id

theorem ids_eq (c : Chart) : c.ids = c.allStates.map State.id := rfl

theorem mem_ids_of_mem {c : Chart} {s : State} (h : s ∈ c.allStates) : s.id ∈ c.ids :=
  List.mem_map_of_mem h

theorem state_eq_of_id {c : Chart} (hn : c.ids.Nodup) {x y : State} (hx : x ∈ c.allStates)
    (hy : y ∈ c.allStates) (h : x.id = y.id) : x = y :=
  map_inj_on State.id (by rw [← ids_eq]; exact hn) hx hy h

theorem idxOf_seg {α : Type} [DecidableEq α] (A D B : List α) (a : α) (h : a ∉ A) :
    (A ++ a :: D ++ B).idxOf a = A.length := by
  have h1 : a ∈ A ++ a :: D := by simp
  rw [List.idxOf_append]; simp only [h1, ite_true]; rw [List.idxOf_append]; simp [h]

/-- A subtree slice of the document order, as a split of `ids`. -/
theorem slice_ids {c : Chart} (hn : c.ids.Nodup) {s : State} (hs : s ∈ c.allStates) :
    ∃ A B, c.ids = A ++ s.id :: s.descIds ++ B ∧ A.length = c.ix s := by
  obtain ⟨pre, post, h⟩ := State.mem_flattenList_slice c.states s hs
  have hids : c.ids = pre.map State.id ++ s.id :: s.descIds ++ post.map State.id := by
    rw [ids_eq]
    unfold Chart.allStates; rw [h]
    simp [State.descIds_eq]
  refine ⟨pre.map State.id, post.map State.id, hids, ?_⟩
  unfold Chart.ix
  have hnd := hn
  rw [hids] at hnd ⊢
  have : s.id ∉ pre.map State.id := by
    simp only [List.nodup_append, List.nodup_cons, List.mem_append, List.mem_cons] at hnd
    obtain ⟨⟨_, _, h3⟩, _⟩ := hnd
    intro hm
    exact h3 _ hm _ (Or.inl rfl) rfl
  rw [idxOf_seg _ _ _ _ this]

/-- The proper descendants of a state are the states after it, inside its subtree. -/
theorem mem_descIds_iff {c : Chart} (hn : c.ids.Nodup) {x y : State} (hx : x ∈ c.allStates)
    (hy : y ∈ c.allStates) :
    y.id ∈ x.descIds ↔ c.ix x < c.ix y ∧ c.ix y < c.ix x + x.flatten.length := by
  obtain ⟨A, B, h, hA⟩ := slice_ids hn hx
  have key := seg_idx A x.descIds B x.id y.id (h ▸ hn) (h ▸ mem_ids_of_mem hy)
  have hlen : x.flatten.length = 1 + x.descIds.length := by
    simp [State.flatten_eq, State.descIds]; omega
  unfold Chart.ix at *
  rw [← h] at key
  rw [key, hA, hlen]
  constructor <;> intro hh <;> refine ⟨?_, ?_⟩ <;> omega

theorem ix_lt {c : Chart} {s : State} (h : s ∈ c.allStates) : c.ix s < c.allStates.length := by
  have := List.idxOf_lt_length_of_mem (mem_ids_of_mem h)
  simpa [ix, ids_eq] using this


theorem ix_of_split {c : Chart} (hn : c.ids.Nodup) {s : State} {P Q : List State}
    (h : c.allStates = P ++ s.flatten ++ Q) : c.ix s = P.length := by
  have hids : c.ids = P.map State.id ++ s.id :: s.descIds ++ Q.map State.id := by
    rw [ids_eq, h]; simp [State.descIds_eq]
  have hnd := hn
  rw [hids] at hnd
  have : s.id ∉ P.map State.id := by
    simp only [List.nodup_append, List.nodup_cons, List.mem_append, List.mem_cons] at hnd
    obtain ⟨⟨_, _, h3⟩, _⟩ := hnd
    intro hm
    exact h3 _ hm _ (Or.inl rfl) rfl
  unfold Chart.ix
  rw [hids, idxOf_seg _ _ _ _ this]; simp

theorem flatten_sub {c : Chart} {q : State} (hq : q ∈ c.allStates) :
    ∀ x ∈ q.flatten, x ∈ c.allStates := by
  obtain ⟨P, Q, h⟩ := State.mem_flattenList_slice c.states q hq
  intro x hx
  unfold Chart.allStates; rw [h]; simp [hx]

/-- A descendant's subtree lies inside its ancestor's. -/
theorem nest {c : Chart} (hn : c.ids.Nodup) {q x : State} (hq : q ∈ c.allStates)
    (hx : x ∈ c.allStates) (h : x.id ∈ q.descIds) :
    c.ix q < c.ix x ∧ c.ix x + x.flatten.length ≤ c.ix q + q.flatten.length := by
  refine ⟨((mem_descIds_iff hn hq hx).mp h).1, ?_⟩
  obtain ⟨P, Q, hPQ⟩ := State.mem_flattenList_slice c.states q hq
  have hxq : x ∈ q.flatten := by
    simp only [State.descIds, List.mem_map] at h
    obtain ⟨x', hx', e⟩ := h
    have : x' ∈ c.allStates := flatten_sub hq x' (by simp [State.flatten_eq, hx'])
    have := state_eq_of_id hn this hx e
    subst this
    simp [State.flatten_eq, hx']
  obtain ⟨pre, post, hp⟩ := State.mem_flatten_slice q x hxq
  have h1 : c.ix q = P.length := ix_of_split hn (by unfold Chart.allStates; exact hPQ)
  have h2 : c.ix x = P.length + pre.length := by
    have := ix_of_split hn (c := c) (s := x) (P := P ++ pre) (Q := post ++ Q)
      (by unfold Chart.allStates; rw [hPQ, hp]; simp)
    simpa using this
  have h3 : q.flatten.length = pre.length + x.flatten.length + post.length := by
    rw [hp]; simp; omega
  omega

theorem desc_trans {c : Chart} (hn : c.ids.Nodup) {q x y : State} (hq : q ∈ c.allStates)
    (hx : x ∈ c.allStates) (hy : y ∈ c.allStates) (h1 : x.id ∈ q.descIds)
    (h2 : y.id ∈ x.descIds) : y.id ∈ q.descIds := by
  have a := nest hn hq hx h1
  have b := (mem_descIds_iff hn hx hy).mp h2
  exact (mem_descIds_iff hn hq hy).mpr ⟨by omega, by omega⟩

end Chart

theorem State.mem_flatten_self (t : State) : t ∈ t.flatten := by simp [State.flatten_eq]

theorem State.mem_flattenList_of_mem : ∀ {cs : List State} {s : State}, s ∈ cs →
    s ∈ State.flattenList cs
  | [], _, h => by simp at h
  | c :: cs, s, h => by
    simp only [State.flattenList, List.mem_append]
    rcases List.mem_cons.mp h with rfl | h
    · exact Or.inl (State.mem_flatten_self _)
    · exact Or.inr (State.mem_flattenList_of_mem h)

mutual
/-- A state of a subtree is its root or a child of a state of the subtree. -/
theorem State.mem_flatten_child : ∀ (t s : State), s ∈ t.flatten →
    s = t ∨ ∃ u ∈ t.flatten, s ∈ u.children
  | .mk i g e ini ie cs ts en ex ds vs dd xs, s, h => by
    simp only [State.flatten, List.mem_cons] at h
    rcases h with h | h
    · exact Or.inl h
    · right
      rcases State.mem_flattenList_child cs s h with h | ⟨u, hu, hs⟩
      · exact ⟨.mk i g e ini ie cs ts en ex ds vs dd xs, by simp [State.flatten], by
          simpa [State.children] using h⟩
      · exact ⟨u, by simp [State.flatten, hu], hs⟩
theorem State.mem_flattenList_child : ∀ (cs : List State) (s : State),
    s ∈ State.flattenList cs → s ∈ cs ∨ ∃ u ∈ State.flattenList cs, s ∈ u.children
  | [], s, h => by simp [State.flattenList] at h
  | c :: cs, s, h => by
    simp only [State.flattenList, List.mem_append] at h
    rcases h with h | h
    · rcases State.mem_flatten_child c s h with rfl | ⟨u, hu, hs⟩
      · exact Or.inl (by simp)
      · exact Or.inr ⟨u, by simp [State.flattenList, hu], hs⟩
    · rcases State.mem_flattenList_child cs s h with h | ⟨u, hu, hs⟩
      · exact Or.inl (by simp [h])
      · exact Or.inr ⟨u, by simp [State.flattenList, hu], hs⟩
end

namespace Chart

theorem find_pair {l : List (Option State × State)} (hnd : (l.map (·.2.id)).Nodup)
    {r : Option State} {s : State} (hp : (r, s) ∈ l) :
    l.find? (fun p => p.2.id == s.id) = some (r, s) := by
  induction l with
  | nil => simp at hp
  | cons a l ih =>
    simp only [List.map_cons, List.nodup_cons, List.mem_map] at hnd
    rw [List.find?_cons]
    by_cases h : a.2.id == s.id
    · simp only [h]
      rcases List.mem_cons.mp hp with e | hl
      · rw [← e]
      · exact absurd ⟨(r, s), hl, (beq_iff_eq.mp h).symm⟩ hnd.1
    · simp only [h]
      rcases List.mem_cons.mp hp with e | hl
      · rw [← e] at h; simp at h
      · exact ih (by simpa using hnd.2) hl

theorem parented_ids (c : Chart) : c.parented.map (·.2.id) = c.ids := by
  have := congrArg (List.map State.id) (State.parentedList_snd none c.states)
  simpa [Chart.parented, Chart.ids, Chart.allStates, List.map_map, Function.comp_def] using this

theorem parentOf_eq {c : Chart} (hn : c.ids.Nodup) {r : Option State} {s : State}
    (hp : (r, s) ∈ c.parented) : c.parentOf s = r := by
  unfold Chart.parentOf
  rw [find_pair (by rw [parented_ids]; exact hn) hp]
  rfl

theorem parented_of_mem {c : Chart} {s : State} (h : s ∈ c.allStates) :
    ∃ r, (r, s) ∈ c.parented := by
  have : s ∈ c.parented.map (·.2) := by
    unfold Chart.parented; rw [State.parentedList_snd]; exact h
  simpa using this

theorem parentOf_top {c : Chart} (hn : c.ids.Nodup) {s : State} (h : s ∈ c.states) :
    c.parentOf s = none :=
  parentOf_eq hn (State.parentedList_of_top none c.states s h)

theorem parentOf_child {c : Chart} (hn : c.ids.Nodup) {u s : State} (hu : u ∈ c.allStates)
    (hs : s ∈ u.children) : c.parentOf s = some u :=
  parentOf_eq hn (State.parentedList_of_child none c.states u s hu hs)

theorem parentOf_some {c : Chart} (hn : c.ids.Nodup) {s p : State} (hs : s ∈ c.allStates)
    (h : c.parentOf s = some p) : p ∈ c.allStates ∧ s ∈ p.children := by
  obtain ⟨r, hr⟩ := parented_of_mem hs
  rw [parentOf_eq hn hr] at h
  subst h
  rcases State.parentedList_mem none c.states _ s hr with ⟨h1, _⟩ | ⟨u, hu, h1, h2⟩
  · simp at h1
  · cases h1; exact ⟨hu, h2⟩

theorem parentOf_none {c : Chart} (hn : c.ids.Nodup) {s : State} (hs : s ∈ c.allStates)
    (h : c.parentOf s = none) : s ∈ c.states := by
  obtain ⟨r, hr⟩ := parented_of_mem hs
  rw [parentOf_eq hn hr] at h
  subst h
  rcases State.parentedList_mem none c.states _ s hr with ⟨_, h2⟩ | ⟨u, hu, h1, h2⟩
  · exact h2
  · simp at h1

/-- The ancestors are proper, with the state inside each one's subtree. -/
theorem ancestorsF_sound {c : Chart} (hn : c.ids.Nodup) : ∀ (n : Nat) {s : State},
    s ∈ c.allStates → ∀ q ∈ c.ancestorsF n s, q ∈ c.allStates ∧ s.id ∈ q.descIds
  | 0, s, hs, q, hq => by simp [Chart.ancestorsF] at hq
  | n + 1, s, hs, q, hq => by
    unfold Chart.ancestorsF at hq
    cases hp : c.parentOf s with
    | none => simp [hp] at hq
    | some p =>
      simp only [hp, List.mem_cons] at hq
      obtain ⟨hpS, hsp⟩ := parentOf_some hn hs hp
      have hsd : s.id ∈ p.descIds := by
        simp only [State.descIds, List.mem_map]
        exact ⟨s, State.mem_flattenList_of_mem hsp, rfl⟩
      rcases hq with rfl | hq
      · exact ⟨hpS, hsd⟩
      · obtain ⟨h1, h2⟩ := ancestorsF_sound hn n hpS q hq
        exact ⟨h1, desc_trans hn h1 hpS hs h2 hsd⟩

theorem ancestorsF_sorted {c : Chart} (hn : c.ids.Nodup) : ∀ (n : Nat) {s : State},
    s ∈ c.allStates → (c.ancestorsF n s).Pairwise (fun u v => c.ix v < c.ix u)
  | 0, s, hs => by simp [Chart.ancestorsF]
  | n + 1, s, hs => by
    unfold Chart.ancestorsF
    cases hp : c.parentOf s with
    | none => simp
    | some p =>
      obtain ⟨hpS, _⟩ := parentOf_some hn hs hp
      simp only [List.pairwise_cons]
      refine ⟨fun q hq => ?_, ancestorsF_sorted hn n hpS⟩
      obtain ⟨h1, h2⟩ := ancestorsF_sound hn n hpS q hq
      exact ((mem_descIds_iff hn h1 hpS).mp h2).1

theorem ancestorsF_complete {c : Chart} (hn : c.ids.Nodup) : ∀ (n : Nat) {s q : State},
    s ∈ c.allStates → q ∈ c.allStates → s.id ∈ q.descIds → c.ix s < n →
    q ∈ c.ancestorsF n s
  | 0, s, q, hs, hq, h, hn0 => by omega
  | n + 1, s, q, hs, hq, h, hlt => by
    have hsq : s ∈ q.flatten ∧ s ≠ q := by
      simp only [State.descIds, List.mem_map] at h
      obtain ⟨x', hx', e⟩ := h
      have : x' ∈ c.allStates := flatten_sub hq x' (by simp [State.flatten_eq, hx'])
      have := state_eq_of_id hn this hs e
      subst this
      refine ⟨by simp [State.flatten_eq, hx'], fun hh => ?_⟩
      subst hh
      have := ((mem_descIds_iff hn hq hs).mp (by
        simp only [State.descIds, List.mem_map]; exact ⟨x', hx', e⟩)).1
      omega
    rcases State.mem_flatten_child q s hsq.1 with h1 | ⟨u, hu, hsu⟩
    · exact absurd h1 hsq.2
    · have huS : u ∈ c.allStates := flatten_sub hq u hu
      have hpu := parentOf_child hn huS hsu
      unfold Chart.ancestorsF
      rw [hpu]
      simp only [List.mem_cons]
      have hsd : s.id ∈ u.descIds := by
        simp only [State.descIds, List.mem_map]
        exact ⟨s, State.mem_flattenList_of_mem hsu, rfl⟩
      have hix := ((mem_descIds_iff hn huS hs).mp hsd).1
      rw [State.flatten_eq] at hu
      rcases List.mem_cons.mp hu with rfl | hu
      · exact Or.inl rfl
      · right
        apply ancestorsF_complete hn n huS hq _ (by omega)
        simp only [State.descIds, List.mem_map]
        exact ⟨u, hu, rfl⟩

theorem ancestors_complete {c : Chart} (hn : c.ids.Nodup) {s q : State} (hs : s ∈ c.allStates)
    (hq : q ∈ c.allStates) (h : s.id ∈ q.descIds) : q ∈ c.ancestors s :=
  ancestorsF_complete hn _ hs hq h (ix_lt hs)


/-- A state is inside a subtree exactly when its parent is the subtree's root or inside it. -/
theorem desc_iff_parent {c : Chart} (hn : c.ids.Nodup) {q s a : State} (hq : q ∈ c.allStates)
    (hs : s ∈ c.allStates) (hp : c.parentOf s = some a) :
    s.id ∈ q.descIds ↔ q = a ∨ a.id ∈ q.descIds := by
  obtain ⟨haS, hsa⟩ := parentOf_some hn hs hp
  have hsd : s.id ∈ a.descIds := by
    simp only [State.descIds, List.mem_map]
    exact ⟨s, State.mem_flattenList_of_mem hsa, rfl⟩
  constructor
  · intro h
    simp only [State.descIds, List.mem_map] at h
    obtain ⟨x', hx', e⟩ := h
    have hx'S : x' ∈ c.allStates := flatten_sub hq x' (by simp [State.flatten_eq, hx'])
    have := state_eq_of_id hn hx'S hs e
    subst this
    rcases State.mem_flattenList_child q.children x' hx' with h1 | ⟨u, hu, hsu⟩
    · have huq : c.parentOf x' = some q := parentOf_child hn hq h1
      rw [hp] at huq
      exact Or.inl (Option.some.inj huq).symm
    · have huS : u ∈ c.allStates := flatten_sub hq u (by simp [State.flatten_eq, hu])
      have hpu := parentOf_child hn huS hsu
      rw [hp] at hpu
      have := (Option.some.inj hpu).symm
      subst this
      right
      simp only [State.descIds, List.mem_map]
      exact ⟨u, hu, rfl⟩
  · rintro (rfl | h)
    · exact hsd
    · exact desc_trans hn hq haS hs h hsd

theorem find_id_self : ∀ {l : List State} {s : State}, (l.map State.id).Nodup → s ∈ l →
    l.find? (fun x => x.id == s.id) = some s
  | [], s, _, hs => by simp at hs
  | a :: l, s, hnd, hs => by
    simp only [List.map_cons, List.nodup_cons, List.mem_map] at hnd
    rw [List.find?_cons]
    by_cases h : a.id == s.id
    · simp only [h]
      rcases List.mem_cons.mp hs with e | hl
      · rw [e]
      · exact absurd ⟨s, hl, (beq_iff_eq.mp h).symm⟩ hnd.1
    · simp only [h]
      rcases List.mem_cons.mp hs with e | hl
      · rw [← e] at h; simp at h
      · exact find_id_self (by simpa using hnd.2) hl

theorem find_self {c : Chart} (hn : c.ids.Nodup) {s : State} (hs : s ∈ c.allStates) :
    c.find s.id = some s :=
  find_id_self (by rw [← ids_eq]; exact hn) hs

/-- The lowest common ancestor in the pair rule is the deepest common proper ancestor. -/
theorem lca_spec {c : Chart} (hn : c.ids.Nodup) {x y : State} (hx : x ∈ c.allStates)
    (h : LcaParallel c x y) :
    ∃ p ∈ c.allStates, p.kind = .parallel ∧ x.id ∈ p.descIds ∧ y.id ∈ p.descIds ∧
      ∀ q ∈ c.allStates, x.id ∈ q.descIds → y.id ∈ q.descIds → c.ix q ≤ c.ix p := by
  unfold LcaParallel at h
  cases hf : (c.ancestors x).find? (fun p => decide (y.id ∈ p.descIds)) with
  | none => simp [hf] at h
  | some p =>
    simp only [hf] at h
    obtain ⟨hy, as, bs, hl, hb⟩ := List.find?_eq_some_iff_append.mp hf
    have hpm : p ∈ c.ancestors x := by rw [hl]; simp
    obtain ⟨hpS, hxp⟩ := ancestorsF_sound hn _ hx p hpm
    have hsorted := ancestorsF_sorted hn c.allStates.length hx
    refine ⟨p, hpS, h, hxp, by simpa using hy, fun q hq h1 h2 => ?_⟩
    have hqm : q ∈ c.ancestors x := ancestors_complete hn hx hq h1
    have hsorted' : (as ++ p :: bs).Pairwise (fun u v => c.ix v < c.ix u) := by
      unfold Chart.ancestors at hl; rw [← hl]; exact hsorted
    rw [hl] at hqm
    simp only [List.mem_append, List.mem_cons] at hqm
    rcases hqm with hq1 | rfl | hq1
    · have := hb q hq1
      simp [h2] at this
    · exact Nat.le_refl _
    · rw [List.pairwise_append] at hsorted'
      have h3 := (List.pairwise_cons.mp hsorted'.2.1).1 q hq1
      omega


/-- `a` is the position of `s` in the target-set rule: `s` itself, or for a history state its
parent. -/
def PosOf (c : Chart) (s a : State) : Prop :=
  (s.isHistory = false ∧ a = s) ∨ (s.isHistory = true ∧ c.parentOf s = some a)

theorem posOf_of_targetPosition {c : Chart} (hn : c.ids.Nodup) {s a : State}
    (hs : s ∈ c.allStates) (h : targetPosition c s.id = some a) : PosOf c s a := by
  unfold targetPosition at h
  rw [find_self hn hs] at h
  simp only at h
  by_cases hh : s.isHistory = true
  · simp only [hh, ite_true] at h
    exact Or.inr ⟨hh, h⟩
  · have : s.isHistory = false := by simpa using hh
    simp only [this] at h
    exact Or.inl ⟨this, (Option.some.inj h).symm⟩

theorem posOf_mem {c : Chart} (hn : c.ids.Nodup) {s a : State} (hs : s ∈ c.allStates)
    (h : PosOf c s a) : a ∈ c.allStates := by
  rcases h with ⟨_, rfl⟩ | ⟨_, h⟩
  · exact hs
  · exact (parentOf_some hn hs h).1

/-- A target's position is not inside another position's subtree unless the target is. -/
theorem not_in_pos {c : Chart} (hn : c.ids.Nodup) {a t b : State} (ha : a ∈ c.allStates)
    (ht : t ∈ c.allStates) (hb : PosOf c t b) (hab : a.id ≠ b.id) (h : b.id ∉ a.descIds) :
    t.id ∉ a.descIds := by
  rcases hb with ⟨_, rfl⟩ | ⟨_, hp⟩
  · exact h
  · rw [desc_iff_parent hn ha ht hp]
    rintro (rfl | h')
    · exact hab rfl
    · exact h h'

theorem history_no_desc {c : Chart} (hh : ∀ s ∈ c.allStates, s.isHistory = true → s.children = [])
    {s : State} (hs : s ∈ c.allStates) (h : s.isHistory = true) : s.descIds = [] := by
  simp [State.descIds, hh s hs h, State.flattenList]

/-- What the pair rule gives hareL4's legal target sets, for two targets. -/
theorem pair_legal {c : Chart} (hn : c.ids.Nodup)
    (hh : ∀ s ∈ c.allStates, s.isHistory = true → s.children = [])
    {s t a b : State} (hs : s ∈ c.allStates) (ht : t ∈ c.allStates)
    (hpa : PosOf c s a) (hpb : PosOf c t b) (hpair : PairOk c a b) :
    t.id ∉ s.descIds ∧ s.id ∉ t.descIds ∧
      ∃ p ∈ c.allStates, p.kind = .parallel ∧ s.id ∈ p.descIds ∧ t.id ∈ p.descIds ∧
        ∀ q ∈ c.allStates, s.id ∈ q.descIds → t.id ∈ q.descIds → c.ix q ≤ c.ix p := by
  obtain ⟨hab, h1, h2, hl⟩ := hpair
  have haS := posOf_mem hn hs hpa
  have hbS := posOf_mem hn ht hpb
  have hta : t.id ∉ a.descIds := not_in_pos hn haS ht hpb hab h2
  have hsb : s.id ∉ b.descIds := not_in_pos hn hbS hs hpa (Ne.symm hab) h1
  refine ⟨?_, ?_, ?_⟩
  · rcases hpa with ⟨_, rfl⟩ | ⟨hh', _⟩
    · exact hta
    · rw [history_no_desc hh hs hh']; simp
  · rcases hpb with ⟨_, rfl⟩ | ⟨hh', _⟩
    · exact hsb
    · rw [history_no_desc hh ht hh']; simp
  · obtain ⟨p, hpS, hpk, hap, hbp, hmax⟩ := lca_spec hn haS hl
    refine ⟨p, hpS, hpk, ?_, ?_, ?_⟩
    · rcases hpa with ⟨_, rfl⟩ | ⟨_, hp⟩
      · exact hap
      · rw [desc_iff_parent hn hpS hs hp]; exact Or.inr hap
    · rcases hpb with ⟨_, rfl⟩ | ⟨_, hp⟩
      · exact hbp
      · rw [desc_iff_parent hn hpS ht hp]; exact Or.inr hbp
    · intro q hq hsq htq
      apply hmax q hq
      · rcases hpa with ⟨_, rfl⟩ | ⟨_, hp⟩
        · exact hsq
        · rcases (desc_iff_parent hn hq hs hp).mp hsq with rfl | h
          · exact absurd htq hta
          · exact h
      · rcases hpb with ⟨_, rfl⟩ | ⟨_, hp⟩
        · exact htq
        · rcases (desc_iff_parent hn hq ht hp).mp htq with rfl | h
          · exact absurd hsq hsb
          · exact h

end Chart

end Vertep
