; The C promotion of a byte to an int with 32 bits is nonnegative.
; For a nonzero partial-byte width the remaining byte must fit in r bits.
(set-logic QF_BV)
(declare-fun b () (_ BitVec 8))
(declare-fun r () (_ BitVec 32))
(define-fun promoted () (_ BitVec 32) ((_ zero_extend 24) b))
(assert (and (bvule #x00000001 r) (bvult r #x00000008)))
(assert (xor (= (bvashr promoted r) #x00000000)
             (bvult promoted (bvshl #x00000001 r))))
(check-sat)
