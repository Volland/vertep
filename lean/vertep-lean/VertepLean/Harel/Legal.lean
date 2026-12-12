import VertepLean.Harel.Theorems
import Harel.Core

/-!
# Legal configurations through hareL4

The Configuration Well-Formedness Theorem for the translation of a chart (change
`hareL4-rebase`, task 3.2, design R4): every snapshot reachable by a start and macrosteps has a
legal configuration (W3C SCXML 3.11). vertep's own proof, `VertepLean/Config`, is replaced by
hareL4's `Spec.start_legal` and `Spec.macrostep_legal`.
-/

namespace Vertep.Bridge

open Harel.Core

variable {c : Vertep.Chart} {w : WFChart (Dm c)}

/-- Snapshots reachable by a start and any number of macrosteps. -/
inductive Reach (w : WFChart (Dm c)) : Snapshot (Dm c) w.n → Prop
  | start (s : Snapshot (Dm c) w.n) (f : List (Effect (Dm c).Val)) :
      Spec.Start variant w s f → Reach w s
  | step (s s' : Snapshot (Dm c) w.n) (e : Event (Dm c).Val) (f : List (Effect (Dm c).Val)) :
      Reach w s → Spec.Macrostep variant w s e s' f → Reach w s'

/-- **Configuration well-formedness.** Every reachable snapshot of the translated chart has a
legal configuration: it contains the root, every active state's parent is active, every active
parallel state has all its children active, and every active compound state has exactly one
active child. -/
-- @tg: implements:: [[openspec:formal-model#Configuration Well-Formedness Theorem]]
theorem configuration_wellformedness (_hw : c.toWFChart = .ok w) {s : Snapshot (Dm c) w.n}
    (h : Reach w s) : Legal w s.config := by
  induction h with
  | start s f hs => exact Spec.start_legal variant w s f hs
  | step s s' e f _ hm ih => exact Spec.macrostep_legal variant w s s' e f hm ih

/-- No active compound state has two active children. -/
-- @tg: implements:: [[openspec:formal-model#Configuration Well-Formedness Theorem]]
theorem compound_exclusivity (hw : c.toWFChart = .ok w) {s : Snapshot (Dm c) w.n}
    (h : Reach w s) (i : Fin w.n) (hi : s.config.mem i = true) (hk : w.kind i = .state)
    (ha : w.isAtomic i = false) (j j' : Fin w.n) (hj : w.parent j = some i)
    (hj' : w.parent j' = some i) (mj : s.config.mem j = true) (mj' : s.config.mem j' = true) :
    j' = j := by
  obtain ⟨k, _, _, hu⟩ := (configuration_wellformedness hw h).compound i hi hk ha
  rw [hu j' hj' mj', hu j hj mj]

/-- Every non-history region of an active parallel state is active. -/
-- @tg: implements:: [[openspec:formal-model#Configuration Well-Formedness Theorem]]
theorem parallel_completeness (hw : c.toWFChart = .ok w) {s : Snapshot (Dm c) w.n}
    (h : Reach w s) (i j : Fin w.n) (hi : s.config.mem i = true) (hk : w.kind i = .parallel)
    (hj : w.parent j = some i) (hh : w.isHistory j = false) : s.config.mem j = true :=
  (configuration_wellformedness hw h).parallel i j hi hk hj hh

end Vertep.Bridge
