import Carriers
namespace Chord.Projective
open Chord.Certificates

/-- Big-endian sequence of active and leading zero limbs for ch_div.
    Production arrays are visited in decreasing address order. -/
def word (base q : ℕ) (s : ℕ × ℕ) (v : ℕ) :=
  let t := s.2 * base + v
  (s.1 * base + t / q, t % q)

def readWords (base : ℕ) (ws : List ℕ) (a : ℕ) :=
  ws.foldl (fun u x => u*base + x) a

theorem word_bound {base q r v : ℕ} (size : q < base) (lo : r < q)
    (w : v < base) :
    r*base + v < base*base ∧ (r*base+v)/q < base ∧ (r*base+v)%q < q := by
  have pos : 0 < q := by omega
  have bound : r*base+v < q*base := calc
    _ < (r+1)*base := by rw [Nat.add_mul,one_mul]; omega
    _ ≤ _ := Nat.mul_le_mul_right _ lo
  exact ⟨lt_of_lt_of_le bound (Nat.mul_le_mul_right base size.le),
         (Nat.div_lt_iff_lt_mul pos).mpr (by rw [Nat.mul_comm base q]; exact bound),
         Nat.mod_lt _ pos⟩

theorem word_invariant {q : ℕ} (pos : 0 < q) (base : ℕ) (ws : List ℕ)
    (s : ℕ × ℕ) (r : s.2 < q) :
    let out := ws.foldl (word base q) s
    out.1*q + out.2 = readWords base ws (s.1*q+s.2) ∧ out.2 < q := by
  induction ws generalizing s with
  | nil => exact ⟨rfl,r⟩
  | cons v ws ih =>
    have eq : (word base q s v).1*q + (word base q s v).2 =
        (s.1*q+s.2)*base+v := by
      simp only [word]
      rw [Nat.add_mul,Nat.add_assoc,Nat.div_add_mod' _ _]
      ring
    have step := ih (word base q s v) (Nat.mod_lt _ pos)
    rw [eq] at step
    exact step

theorem word_division {q : ℕ} (pos : 0 < q) (base : ℕ) (ws : List ℕ) :
    ws.foldl (word base q) (0,0) =
      (readWords base ws 0 / q, readWords base ws 0 % q) := by
  obtain ⟨eq,r⟩ := word_invariant pos base ws (0,0) pos
  simp only [Nat.zero_mul, Nat.zero_add] at eq
  rw [← eq]
  apply Prod.ext
  · dsimp only
    rw [Nat.mul_comm _ q, Nat.mul_add_div pos, Nat.div_eq_of_lt r, Nat.add_zero]
  · dsimp only
    rw [Nat.mul_comm _ q, Nat.mul_add_mod, Nat.mod_eq_of_lt r]

theorem product_eq (qs : List ℕ) (a : ℕ) : qs.foldl (· * ·) a = a * qs.prod := by
  induction qs generalizing a with
  | nil => simp
  | cons q qs ih => simp only [List.foldl_cons,ih,List.prod_cons,mul_assoc]

/-- At each division the integer entering the routine and its quotient
    are positive. All quotients are exact, and the last is the residue. -/
def exactScan : List ℕ → ℕ → ℕ → Prop
  | [], start, finish => start = finish ∧ 0 < start
  | q::qs, start, finish =>
    0 < q ∧ start % q = 0 ∧ 0 < start/q ∧ exactScan qs (start/q) finish

theorem divide_list (qs : List ℕ) {rest : ℕ} (nz : 0 < qs.prod * rest) :
    exactScan qs (qs.prod * rest) rest := by
  induction qs with
  | nil => simpa [exactScan] using nz
  | cons q qs ih =>
    rw [List.prod_cons,Nat.mul_assoc] at nz ⊢
    have qp := Nat.pos_of_mul_pos_right nz
    have rp := Nat.pos_of_mul_pos_left nz
    rw [exactScan,Nat.mul_mod_right,Nat.mul_div_cancel_left _ qp]
    exact ⟨qp,rfl,rp,ih rp⟩

def products (qs : List ℕ) : Prop :=
  ∀ (before batch after : List ℕ), qs = before ++ batch ++ after →
    let order := modulus qs + 1
    let residue := 4 * before.prod * after.prod
    batch.foldl (· * ·) 1 = batch.prod ∧
    batch.prod * residue = order ∧ batch.prod ≤ order ∧
    exactScan batch order residue ∧ exactScan batch batch.prod 1 ∧
    ∀ q ∈ batch, 0 < q ∧ q % 2 = 1

theorem positive (qs : List ℕ) (all : ∀ q ∈ qs, 0 < q) : 0 < qs.prod := by
  induction qs with
  | nil => simp
  | cons q qs ih =>
    rw [List.prod_cons]
    exact Nat.mul_pos (all q (List.mem_cons_self ..))
      (ih (fun r mem => all r (List.mem_cons_of_mem _ mem)))

theorem products_ok {qs : List ℕ} (prime : PrimeList qs) : products qs := by
  intro before batch after eq order residue
  have pos : 0 < qs.prod := by
    apply positive
    intro q hq
    have h := (prime.2 q hq).1.1
    omega
  have full : order = 4 * qs.prod := by
    unfold order modulus
    rw [product_eq,one_mul]
    omega
  have link : batch.prod * residue = order := by
    rw [full,eq,List.prod_append,List.prod_append]
    unfold residue
    ring
  have hp : 0 < batch.prod * residue := by rw [link,full]; omega
  have hb := Nat.pos_of_mul_pos_right hp
  have hr := Nat.pos_of_mul_pos_left hp
  refine ⟨by rw [product_eq,one_mul],link,?_,?_,?_,?_⟩
  · rw [← link]
    exact Nat.le_mul_of_pos_right _ hr
  · rw [← link]
    exact divide_list batch hp
  · simpa using divide_list (rest:=1) batch (by simpa using hb)
  · intro q hq
    have h := prime.2 q (by rw [eq]; simp [hq])
    exact ⟨lt_of_lt_of_le (by decide : 0 < 2) h.1.1,h.2⟩

theorem scalar128 : products factors128 := products_ok primes128
theorem scalar192 : products factors192 := products_ok primes192
theorem scalar256 : products factors256 := products_ok primes256
#print axioms word_bound
#print axioms word_invariant
#print axioms word_division
#print axioms divide_list
#print axioms scalar128
#print axioms scalar192
#print axioms scalar256
end Chord.Projective
