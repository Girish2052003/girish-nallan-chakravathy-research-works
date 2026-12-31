import Certificates
import FieldCertificates
import Mathlib.Data.Nat.Prime.Defs

/-! Transfer the elementary divisor characterization to Mathlib. -/
namespace Chord.Primality
open Chord.Certificates

theorem p128 : (modulus factors128).Prime := Nat.prime_def.mpr Chord.OrderCheck.p128
theorem p192 : (modulus factors192).Prime := Nat.prime_def.mpr Chord.OrderCheck.p192
theorem p256 : (modulus factors256).Prime := Nat.prime_def.mpr Chord.OrderCheck.p256
#print axioms p128
#print axioms p192
#print axioms p256
end Chord.Primality
