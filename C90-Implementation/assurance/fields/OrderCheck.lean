import Certificates
/-! Computable part of the order certificate. -/
namespace Chord.OrderCheck
open Chord.Certificates

abbrev Raw := Nat × Nat

def times (n : Nat) (u v : Raw) : Raw :=
  ((u.1*v.1 + (n-1)*(u.2*v.2))%n, (u.1*v.2+u.2*v.1)%n)

def power (n : Nat) : Nat → Nat → Raw → Raw
  | 0, _, _ => (1,0)
  | fuel+1, e, z =>
    let t := power n fuel (e/2) (times n z z)
    if e%2 == 0 then t else times n t z

inductive Tree where
  | tip (q : Nat)
  | fork (left right : Tree)

def magnitude : Tree → Nat
  | .tip q => q
  | .fork l r => magnitude l * magnitude r

def raiseBy (n : Nat) : Tree → Raw → Raw
  | .tip q, z => power n 10 q z
  | .fork l r, z => raiseBy n r (raiseBy n l z)

def leaves (n : Nat) : Tree → Raw → Bool
  | .tip q, z => smallCheck q && Nat.gcd z.2 n == 1
  | .fork l r, z => leaves n l (raiseBy n r z) && leaves n r (raiseBy n l z)

def check (n : Nat) (t : Tree) (z : Raw) : Bool :=
  1 < n && (n-1)*(n-1)%n == 1 && 4*n < magnitude t * magnitude t &&
  times n z (z.1,(n-1)*z.2) == (1,0) && raiseBy n t z == (1,0) && leaves n t z

end Chord.OrderCheck
