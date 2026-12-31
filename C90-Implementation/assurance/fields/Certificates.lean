import Std
namespace Chord.Certificates

def modulus (qs : List Nat) := 4 * qs.foldl (· * ·) 1 - 1
def through379 : List Nat := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173, 179, 181, 191, 193, 197, 199, 211, 223, 227, 229, 233, 239, 241, 251, 257, 263, 269, 271, 277, 281, 283, 293, 307, 311, 313, 317, 331, 337, 347, 349, 353, 359, 367, 373, 379]
def factors128 := through379 ++ [701]
def through569 : List Nat := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173, 179, 181, 191, 193, 197, 199, 211, 223, 227, 229, 233, 239, 241, 251, 257, 263, 269, 271, 277, 281, 283, 293, 307, 311, 313, 317, 331, 337, 347, 349, 353, 359, 367, 373, 379, 383, 389, 397, 401, 409, 419, 421, 431, 433, 439, 443, 449, 457, 461, 463, 467, 479, 487, 491, 499, 503, 509, 521, 523, 541, 547, 557, 563, 569]
def factors192 := through569 ++ [607]
def through739 : List Nat := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173, 179, 181, 191, 193, 197, 199, 211, 223, 227, 229, 233, 239, 241, 251, 257, 263, 269, 271, 277, 281, 283, 293, 307, 311, 313, 317, 331, 337, 347, 349, 353, 359, 367, 373, 379, 383, 389, 397, 401, 409, 419, 421, 431, 433, 439, 443, 449, 457, 461, 463, 467, 479, 487, 491, 499, 503, 509, 521, 523, 541, 547, 557, 563, 569, 571, 577, 587, 593, 599, 601, 607, 613, 617, 619, 631, 641, 643, 647, 653, 659, 661, 673, 677, 683, 691, 701, 709, 719, 727, 733, 739]
def factors256 := through739 ++ [911]

def Prime (N : Nat) : Prop := 2 ≤ N ∧ ∀ d : Nat, d ∣ N → d = 1 ∨ d = N

theorem no_small_divisor {N : Nat} (large : 2 ≤ N)
    (test : ∀ d : Nat, 2 ≤ d → d * d ≤ N → ¬ d ∣ N) : Prime N := by
  refine ⟨large, ?_⟩
  intro d hd
  obtain ⟨k, hk⟩ := hd
  by_cases a : d = 0
  · rw [a, Nat.zero_mul] at hk
    omega
  by_cases b : k = 0
  · rw [b, Nat.mul_zero] at hk
    omega
  by_cases c : d = 1
  · exact Or.inl c
  by_cases e : k = 1
  · rw [e, Nat.mul_one] at hk
    exact Or.inr hk.symm
  rcases Nat.le_total d k with h | h
  · have le : d*d ≤ N := hk.symm ▸ Nat.mul_le_mul_left d h
    exact False.elim (test d (by omega) le ⟨k,hk⟩)
  · have le : k*k ≤ N := hk.symm ▸ Nat.mul_le_mul_right k h
    exact False.elim (test k (by omega) le ⟨d,hk.trans (Nat.mul_comm d k)⟩)

def smallCheck (q : Nat) : Bool :=
  2 ≤ q && q < 31*31 && q % 2 == 1 &&
    (List.range 31).all (fun d => d < 2 || q < d*d || q % d != 0)

theorem smallCheck_sound {q : Nat} (ok : smallCheck q = true) : Prime q ∧ q % 2 = 1 := by
  simp only [smallCheck, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq,
    List.all_eq_true] at ok
  obtain ⟨⟨⟨large,lt⟩,odd⟩,test⟩ := ok
  refine ⟨no_small_divisor large ?_,odd⟩
  intro d lo hi dvd
  have dsmall : d < 31 := by
    by_cases h : d < 31
    · exact h
    have := Nat.mul_le_mul (Nat.le_of_not_gt h) (Nat.le_of_not_gt h)
    omega
  have h := test d (List.mem_range.mpr dsmall)
  have rem := Nat.dvd_iff_mod_eq_zero.mp dvd
  simp [Nat.not_lt.mpr lo, Nat.not_lt.mpr hi, rem] at h

def PrimeList (qs : List Nat) : Prop :=
  qs.Nodup ∧ ∀ q ∈ qs, Prime q ∧ q % 2 = 1

theorem check_prime_list {qs : List Nat} (h : qs.Nodup ∧ qs.all smallCheck = true) :
    PrimeList qs :=
  ⟨h.1, fun q hq => smallCheck_sound ((List.all_eq_true.mp h.2) q hq)⟩

set_option maxRecDepth 8192
set_option maxHeartbeats 2000000
theorem primes128 : PrimeList factors128 := check_prime_list (by decide +kernel)
#print axioms primes128
theorem primes192 : PrimeList factors192 := check_prime_list (by decide +kernel)
#print axioms primes192
theorem primes256 : PrimeList factors256 := check_prime_list (by decide +kernel)
#print axioms primes256
end Chord.Certificates
