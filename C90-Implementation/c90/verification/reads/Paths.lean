import Routing

/-! Non-vacuity of the static API to consumer graph. Reachable here
means present in this call graph, independent of branch conditions. -/
namespace Chord.C90.Trace.Reads

structure Plan where
  entry : Nat
  steps : List Nat

def walk (edges : List Send) (atFn : Nat) : List Nat → Option Nat
  | [] => some atFn
  | k::ks =>
    match edges[k]? with
    | none => none
    | some e => if e.src = atFn then walk edges e.dst ks else none

theorem starts_and_ends {edges : List Send} {entry start atFn pos target : Nat}
    (steps : List Nat) (beginAt : Arrives edges entry start atFn pos)
    (ends : walk edges atFn steps = some target) :
    ∃ finalPos, Arrives edges entry start target finalPos := by
  induction steps generalizing atFn pos with
  | nil =>
    simp [walk] at ends
    exact ends ▸ ⟨pos,beginAt⟩
  | cons k ks ih =>
    cases h : edges[k]? with
    | none => simp [walk,h] at ends
    | some e =>
      by_cases source : e.src = atFn
      · subst atFn
        simp only [walk,h,if_true] at ends
        exact ih (Arrives.next beginAt (List.mem_of_getElem? h)) ends
      · simp [walk,h,source] at ends

def planOK (roots : Roots) (edges : List Send) (b : Consumer) (route : Plan) :=
  (roots route.entry).isSome && decide (walk edges route.entry route.steps = some b.id)

def Accessible (roots : Roots) (edges : List Send) (bodies : List Consumer) :=
  ∀ b ∈ bodies, ∃ entry start, roots entry = some start ∧ Arrives edges entry start b.id start

theorem accessible {roots : Roots} {edges : List Send} {bodies : List Consumer}
    (route : Routed roots edges) (plans : List Plan)
    (pass : bodies.all (fun b => plans.any (planOK roots edges b)) = true) :
    Accessible roots edges bodies := by
  intro b mem
  obtain ⟨plan,_,ok⟩ := List.any_eq_true.mp (List.all_eq_true.mp pass b mem)
  simp only [planOK,Bool.and_eq_true,decide_eq_true_eq] at ok
  cases h : roots plan.entry with
  | none => simp [h] at ok
  | some start =>
    obtain ⟨pos,arrived⟩ := starts_and_ends plan.steps
      (Arrives.begin (entry:=plan.entry) (start:=start)) ok.2
    have eq := (route _ _ h _ _ arrived).1
    exact ⟨plan.entry,start,h,eq ▸ arrived⟩

#print axioms starts_and_ends
#print axioms accessible
end Chord.C90.Trace.Reads
