import Bound

/-! Soundness of the computable order certificate. No field or
    arithmetic hypotheses are needed for the final theorem. -/
namespace Chord.OrderCheck
open Chord.Certificates Chord.Cyclic Chord.Plane

variable {p n : Nat} [NeZero p]

theorem power_sound (dv : p ∣ n) (fuel e : Nat) (z : Raw) (lt : e < 2^fuel) :
    point p (power n fuel e z) =
      pow (law (red p (n-1))) (point p z) e := by
  induction fuel generalizing e z with
  | zero =>
    rw [Nat.pow_zero] at lt
    rw [show e=0 by omega,power,pow]
    rfl
  | succ f ih =>
    let L := law (red p (n-1))
    have step : point p (power n f (e/2) (times n z z)) =
        pow L (point p z) (2 * (e/2)) := by
      rw [Nat.pow_succ] at lt
      rw [ih _ _ ((Nat.div_lt_iff_lt_mul (by decide : 0 < 2)).mpr lt),reduce_times dv,pow_mul]
      have sq : pow L (point p z) 2 = L.mul (point p z) (point p z) := by
        rw [pow,pow,pow,L.lhs]
      rw [sq]
      rfl
    rw [power]
    split
    · rename_i h
      have t := beq_iff_eq.mp h
      exact step.trans (congrArg (pow L (point p z)) (by omega))
    · rename_i h
      have t : e%2 ≠ 0 := fun he => h (beq_iff_eq.mpr he)
      rw [reduce_times dv,step]
      have endstep : pow L (point p z) e = L.mul (pow L (point p z) (2*(e/2))) (point p z) := by
        rw [← show 2*(e/2)+1=e by omega]
        change pow L (point p z) (2*(e/2)+1) =
          L.mul (pow L (point p z) (2*((2*(e/2)+1)/2))) (point p z)
        rw [show (2*(e/2)+1)/2=e/2 by omega,pow]
      exact endstep.symm

def small : Tree → Prop
  | .tip q => q < 2^10
  | .fork l r => small l ∧ small r

theorem sizes {t : Tree} {z : Raw} (ok : leaves n t z = true) : small t := by
  induction t generalizing z with
  | tip q =>
    simp only [leaves,smallCheck,Bool.and_eq_true,decide_eq_true_eq] at ok
    change q < 1024
    have := ok.1.1.1.2
    omega
  | fork l r hl hr =>
    simp only [leaves,Bool.and_eq_true] at ok
    exact ⟨hl ok.1,hr ok.2⟩

theorem raise_sound (dv : p ∣ n) (t : Tree) (z : Raw) (st : small t) :
    point p (raiseBy n t z) =
      pow (law (red p (n-1))) (point p z) (magnitude t) := by
  induction t generalizing z with
  | tip q => exact power_sound dv 10 q z st
  | fork l r hl hr =>
    rw [raiseBy,hr _ st.2,hl _ st.1,magnitude,pow_mul]

theorem cofactor (dv : p ∣ n) (hp : Prime p) (t : Tree) (z : Raw) (ok : leaves n t z = true)
    (q : Nat) (hq : Prime q) (qt : q ∣ magnitude t) :
    pow (law (red p (n-1))) (point p z) (magnitude t / q) ≠ point p (1,0) := by
  induction t generalizing z with
  | tip r =>
    simp only [leaves,Bool.and_eq_true,beq_iff_eq] at ok
    change q ∣ r at qt
    have eq : q = r := ((smallCheck_sound ok.1).1.2 q qt).resolve_left (by have := hq.1; omega)
    rw [magnitude,← eq,Nat.div_self (by have := hq.1; omega : 0 < q),pow,pow,
      (law _).lhs]
    intro bad
    have eq2 := congrArg (fun w : V p => w.2.val) bad
    change z.2%p = 0%p at eq2
    rw [Nat.zero_mod] at eq2
    have f := Nat.dvd_gcd (Nat.dvd_iff_mod_eq_zero.mpr eq2) dv
    rw [ok.2] at f
    have := Nat.eq_one_of_dvd_one f
    have := hp.1
    omega
  | fork l r hl hr =>
    have sm := sizes ok
    simp only [leaves,Bool.and_eq_true] at ok
    rw [magnitude] at qt ⊢
    rcases prime_mul hq qt with ql|qr
    · have h := hl _ ok.1 ql
      rw [raise_sound dv r _ sm.2,←pow_mul] at h
      rw [Nat.mul_comm (magnitude l),Nat.mul_div_assoc _ ql]
      exact h
    · have h := hr _ ok.2 qr
      rw [raise_sound dv l _ sm.1,←pow_mul] at h
      rw [Nat.mul_div_assoc _ qr]
      exact h

theorem sound {t : Tree} {z : Raw} (ok : check n t z = true) : Prime n := by
  simp only [check,Bool.and_eq_true,decide_eq_true_eq,beq_iff_eq] at ok
  obtain ⟨⟨⟨⟨⟨large,cc⟩,bound⟩,normOne⟩,full⟩,leaf⟩ := ok
  apply no_small_divisor large
  intro d d2 dd dvd
  obtain ⟨p,hp,pd⟩ := divisor d2
  have dv := Nat.dvd_trans pd dvd
  have positive := hp.1
  letI : NeZero p := ⟨by omega⟩
  let c := red p (n-1)
  have hc : c*c = red p 1 := by
    unfold c
    rw [← red_is_mul,← red_mod dv,cc]
  have hx : onCircle c (point p z) := by
    have h := congrArg (point p) normOne
    rw [reduce_times dv] at h
    simp only [point,red_is_mul] at h
    exact h
  have unit : pow (law c) (point p z) (magnitude t) = (law c).e := by
    have h := congrArg (point p) full
    rw [raise_sound dv _ _ (sizes leaf)] at h
    exact h
  have pos : 0 < magnitude t := by
    by_cases h : magnitude t = 0
    · rw [h,Nat.zero_mul] at bound
      omega
    · omega
  have le := order_bound hp hc hx (magnitude t) pos unit (cofactor dv hp t z leaf)
  have sd := Nat.le_of_dvd (by omega : 0 < d) pd
  have small := Nat.le_trans (Nat.mul_le_mul sd sd) dd
  have sq := Nat.mul_le_mul le le
  have e : 2*p*(2*p)=4*(p*p) := by
    rw [show 4=2*2 by rfl]
    ac_rfl
  rw [e] at sq
  omega
#print axioms sound
end Chord.OrderCheck
