import Torsion

/-! Propagate the prime product through a batch of live slot choices.
    The two homomorphism obligations occur only for selected quotients. -/
namespace Chord.ActionLinks.Geometry
open Chord.Abscissa Chord.Projective
open Chord.C90.Schedule Chord.C90.ZWords
open Chord.Affine (Chart)

variable {h n ell a bits : ℕ} [Fact (2*h+1).Prime] {Γ : Type} [AddCommGroup Γ]
variable {s : Frame (R h)} {e : ℤ}

def image (s : Frame (R h)) (v : Visit) (P : XP (2*h+1)) :=
  transport (kernelList s.f (kernel s v).1 v.ell) (strip s v P).1

def Images (s : Frame (R h)) (v : Visit) :=
  v.e ≠ 0 → readyBit s v →
    Mapped s.f (Orbit.proposed s v) (strip s v s.left).1 (image s v s.left) ∧
    Mapped s.f (Orbit.proposed s v) (strip s v s.right).1 (image s v s.right)

theorem frame_choice (s : Frame (R h)) (v : Visit) :
    (takeStep s v).left =
        (if v.e ≠ 0 ∧ readyBit s v then image s v s.left else (strip s v s.left).1) ∧
    (takeStep s v).right =
        (if v.e ≠ 0 ∧ readyBit s v then image s v s.right else (strip s v s.right).1) := by
  simp only [takeStep,image,readyBit,decide_eq_true_eq,and_self]

def success (s : Frame (R h)) (v : Visit) :=
  (kernel s v).2 = true ∧ (strip s v s.left).2 = true ∧
  (strip s v s.right).2 = true ∧
  (readyBit s v = true ↔ (kernel s v).1.2 ≠ 0)

theorem consume (m : (2*h+1)%4 = 3) (prime : Nat.Prime ell) (odd : ell%2 = 1)
    (pos : 0 < a) (ok : Bound s (ell*a)) (maps : Images s (visit a ell e)) :
    success s (visit a ell e) ∧ Bound (takeStep s (visit a ell e)) a := by
  let v := visit a ell e
  obtain ⟨G,inst,A,B,C,g,cfg,rep,kill⟩ := ok.selected e
  have st := step_geometry m ok.1 cfg rep pos prime odd kill
  have condition := (readiness m ok.1.1 cfg rep pos prime odd kill).trans
    (not_congr (suffix_kernel cfg rep pos ell).z_zero.symm)
  refine ⟨⟨st.1,st.2.1,st.2.2.1,condition⟩,st.2.2.2.1,?_⟩
  have l := strip_shrinks ok.2.1 odd e
  have r := strip_shrinks ok.2.2 odd e
  rw [Orbit.commit_value s v,(frame_choice s v).1,(frame_choice s v).2]
  by_cases use : v.e ≠ 0 ∧ readyBit s v
  · obtain ⟨left,right⟩ := maps use.1 use.2
    exact by
      simp only [if_pos use]
      exact ⟨l.transport left,r.transport right⟩
  · simpa only [if_neg use] using And.intro l r

variable (degree : Fin n → Γ)

def Each (property : Frame (R h) → Visit → Prop) :
    List (Fin n × Visit) → Frame (R h) → State Γ n → Prop
  | [], _, _ => True
  | (i,v)::vs, s, x =>
    let k := {v with e := x.2 i}
    property s k ∧ Each property vs (takeStep s k) (advance degree x (i,readyBit s k))

variable {c : FieldCtx h} {qs : List ℕ} {is : List (Fin qs.length)}
variable (d : Fin qs.length → Γ)

theorem all_visits (ctx : Context c qs bits) (is : List (Fin qs.length))
    (s : Frame (R h)) (x : State Γ qs.length) (ok : Bound s (is.map qs.get).prod)
    (maps : Each d Images (sequence qs.get is) s x) :
    Each d success (sequence qs.get is) s x ∧
      Bound (execute d (sequence qs.get is) s x).frame 1 := by
  induction is generalizing s x with
  | nil => exact ⟨trivial,ok⟩
  | cons i is ih =>
    let v := visit (is.map qs.get).prod (qs.get i) (x.2 i)
    rw [sequence,Each] at maps
    rw [List.map_cons,List.prod_cons] at ok
    have q := ctx.fac.primes.2 _ (List.get_mem qs i)
    have pos := positive (degree_ok ctx) is
    obtain ⟨pass,rest⟩ := consume (e:=x.2 i) ctx.profile.mod4 (Nat.prime_def.mpr q.1) q.2 pos ok maps.1
    have next := ih _ (advance d x (i,readyBit s v)) rest maps.2
    exact ⟨⟨pass,next.1⟩,next.2⟩

theorem exhausted {F P : XP (2*h+1)} (t : Torsion F P 1) : P.2 = 0 := by
  obtain ⟨_,_,_,_,_,_,_,pt,kill⟩ := t
  rw [one_nsmul] at kill
  exact pt.z_zero.mpr kill

variable {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]
variable {A : R h} {C : Chart A 1 G} {W : Chart A (-1) T}

theorem ordered_batch (ctx : Context c qs bits) (bounds : InBounds is)
    (x : Digest bits) (st : State Γ qs.length)
    (valid : Carriers.chi (A^2-4) = -1)
    (setup : Setup C W (Extracted.start_curve A).1 (Extracted.start_curve A).2)
    (curve : Fintype.card G = 2*h+1+1) (twist : Fintype.card T = 2*h+1+1)
    (maps : Each d Images (sequence qs.get is) (prepareFrame bits A (plan h qs x A is)) st) :
    let p := plan h qs x A is
    let r := eventRun d bits p A st
    Each d success p.visits (prepareFrame bits A p) st ∧ good r.frame ∧
      r.frame.left.2 = 0 ∧ r.frame.right.2 = 0 ∧
      Carriers.chi ((Projective.normalize r.frame.f (invBits c))^2-4) = -1 := by
  let p := plan h qs x A is
  have src := initial_frame ctx.profile x.raw valid p.swap
  have bound := cofactor_bound setup curve twist src (ready_indices ctx bounds).exactOrder
  obtain ⟨pass,endstate⟩ :=
    all_visits d ctx is (prepareFrame bits A p) st bound maps
  exact ⟨pass,endstate.1,exhausted endstate.2.1,exhausted endstate.2.2,
    (normalized ctx.profile endstate.1.1 _ (inv_schedule c)).2⟩

/-- A check on both carrier arrays at the end of the actual visit list,
    immediately before finish_curve. -/
theorem last_digits (ctx : Context c qs bits) (bounds : InBounds is)
    (x : Digest bits) (st : State Γ qs.length) {xs : Abscissa.Array.Digits}
    (input : Represents c xs A) (rng : InRange st)
    (valid : Carriers.chi (A^2-4) = -1)
    (setup : Setup C W (Extracted.start_curve A).1 (Extracted.start_curve A).2)
    (curve : Fintype.card G = 2*h+1+1) (twist : Fintype.card T = 2*h+1+1)
    (maps : Each d Images (sequence qs.get is) (prepareFrame bits A (plan h qs x A is)) st) :
    let frame := (inner c qs is x.bytes xs st.2).frame
    frame.left.2 = Abscissa.Array.cleared c ∧ frame.right.2 = Abscissa.Array.cleared c := by
  have fit := (inner_exact ctx d bounds x input rng).1
  have facts := ordered_batch d ctx bounds x st valid setup curve twist maps
  have l := fit.2.1.2
  have r := fit.2.2.2
  dsimp only at facts
  rw [facts.2.2.1] at l
  rw [facts.2.2.2.1] at r
  exact ⟨mont_unique l (Abscissa.Array.cleared_exact c),
    mont_unique r (Abscissa.Array.cleared_exact c)⟩

#print axioms last_digits
#print axioms frame_choice
#print axioms consume
#print axioms all_visits
#print axioms exhausted
#print axioms ordered_batch
end Chord.ActionLinks.Geometry
