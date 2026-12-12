import VertepLean.Harel.Legal

/-! # The step theorems through hareL4, applied -/

namespace Vertep.Test.Harel

open Harel.Core Vertep.Bridge

/-- The determinism theorem quantifies over every translated chart, snapshot and event, and its
conclusion covers the effect list as well as the new snapshot. -/
-- @tg: verifies:: [[openspec:formal-model#Step Determinism Theorem#Theorem stated over all inputs]] {level: unit}
-- @tg: verifies:: [[openspec:formal-model#Step Determinism Theorem#Effects included]] {level: unit}
theorem determinism_covers_effects {c : Vertep.Chart} {w : WFChart (Dm c)}
    (hw : c.toWFChart = .ok w) (s : Snapshot (Dm c) w.n) (e : Event (Dm c).Val)
    (s₁ s₂ : Snapshot (Dm c) w.n) (f₁ f₂ : List (Effect (Dm c).Val))
    (h₁ : Spec.Macrostep variant w s e s₁ f₁) (h₂ : Spec.Macrostep variant w s e s₂ f₂) :
    f₁ = f₂ ∧ s₁ = s₂ :=
  let h := step_deterministic hw s e s₁ s₂ f₁ f₂ h₁ h₂
  ⟨h.2, h.1⟩

/-- Two selected transitions have disjoint exit sets. -/
-- @tg: verifies:: [[openspec:formal-model#Transition Selection Theorem#Conflict-free set]] {level: unit}
theorem selection_conflict_free {c : Vertep.Chart} {w : WFChart (Dm c)}
    (hw : c.toWFChart = .ok w) (m : Mach (Dm c) w.n) (ev : Option String)
    (cands : List (TId w.n)) (S : TId w.n → Bool) (m' : Mach (Dm c) w.n)
    (h : Interp.select variant w m ev = (cands, S, m')) (t u : TId w.n)
    (ht : S t = true) (hu : S u = true) (hne : t ≠ u) (s : Fin w.n) :
    ¬ ((w.exitSet m.snap.config m.snap.history t).mem s = true ∧
      (w.exitSet m.snap.config m.snap.history u).mem s = true) :=
  (transition_selection hw m ev cands S m' h).2.1 t u ht hu hne s

/-- The selected set is optimal for the variant's priority. -/
-- @tg: verifies:: [[openspec:formal-model#Transition Selection Theorem#Priority respected]] {level: unit}
theorem selection_priority {c : Vertep.Chart} {w : WFChart (Dm c)}
    (hw : c.toWFChart = .ok w) (m : Mach (Dm c) w.n) (ev : Option String)
    (cands : List (TId w.n)) (S : TId w.n → Bool) (m' : Mach (Dm c) w.n)
    (h : Interp.select variant w m ev = (cands, S, m')) :
    Spec.Optimal variant w m.snap.config m.snap.history cands S :=
  (transition_selection hw m ev cands S m' h).2.2

/-- Every declaration a start issues names a `<data>` item of the chart. -/
-- @tg: verifies:: [[openspec:formal-model#Type Soundness Statement#No undeclared locations]] {level: unit}
theorem no_undeclared_locations {c : Vertep.Chart} {w : WFChart (Dm c)}
    (hw : c.toWFChart = .ok w) (cfg) (d) (h : Instr.declare cfg d ∈ startInstrs w) :
    ∃ s, ∃ d' ∈ (w.state s).data, d'.id = d.id :=
  (requests_declared hw).1 cfg d h

/-- No compound state active after a start and any macrosteps has two active children. -/
-- @tg: verifies:: [[openspec:formal-model#Configuration Well-Formedness Theorem#Compound exclusivity]] {level: unit}
theorem step_compound_exclusive {c : Vertep.Chart} {w : WFChart (Dm c)}
    (hw : c.toWFChart = .ok w) {s : Snapshot (Dm c) w.n} (h : Reach w s) (i : Fin w.n)
    (hi : s.config.mem i = true) (hk : w.kind i = .state) (ha : w.isAtomic i = false)
    (j j' : Fin w.n) (hj : w.parent j = some i) (hj' : w.parent j' = some i)
    (mj : s.config.mem j = true) (mj' : s.config.mem j' = true) : j' = j :=
  compound_exclusivity hw h i hi hk ha j j' hj hj' mj mj'

/-- Every region of an active parallel state is active. -/
-- @tg: verifies:: [[openspec:formal-model#Configuration Well-Formedness Theorem#Parallel completeness]] {level: unit}
theorem step_parallel_complete {c : Vertep.Chart} {w : WFChart (Dm c)}
    (hw : c.toWFChart = .ok w) {s : Snapshot (Dm c) w.n} (h : Reach w s) (i j : Fin w.n)
    (hi : s.config.mem i = true) (hk : w.kind i = .parallel) (hj : w.parent j = some i)
    (hh : w.isHistory j = false) : s.config.mem j = true :=
  parallel_completeness hw h i j hi hk hj hh

end Vertep.Test.Harel
