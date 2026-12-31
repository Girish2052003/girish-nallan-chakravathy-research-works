(* Logical cursor on a byte list. The C pointer interpretation is separate. *)
require import AllCore List StdOrder IntDiv Tape.
import IntOrder.

op required_length (supported:bool) (maxsize width count:int) =
  if supported /\ width <= maxsize %/ count then width*count else 0.

op gate (dst data supported:bool) (maxsize width count length:int) =
  dst /\ data /\ length <> 0 /\ length = required_length supported maxsize width count.

lemma guard_exact dst data supported maxsize width count length :
  0 < count => 0 < width =>
   (gate dst data supported maxsize width count length <=>
      dst /\ data /\ supported /\ length = width*count /\ length <= maxsize).
proof.
move=> n w.
have p : 0 < width*count by apply mulr_gt0.
by rewrite /gate /required_length lez_divRL //; smt().
qed.

lemma gate_division dst data supported maxsize width count length :
  0 < count => 0 < width =>
  gate dst data supported maxsize width count length => length %/ count = width.
proof.
move=> n w; rewrite guard_exact // => -[_ [_ [_ [-> _]]]].
by rewrite mulzK //; smt().
qed.

module Cursor = {
  var rest : int list
  var left, width : int
  proc read(n:int) : int list option = {
    var r;
    r <- None;
    if (n <> 0 /\ n = width /\ n <= left) {
      r <- Some (take n rest);
      rest <- drop n rest;
      left <- left - n;
    }
    return r;
  }

  proc collect(xs:int list, w count:int) : (int list) list * int = {
    var blocks, row, i;
    rest <- xs;
    left <- size xs;
    width <- w;
    i <- 0;
    blocks <- [];
    while (i < count) {
      row <@ read(w);
      blocks <- rcons blocks (oget row);
      i <- i+1;
    }
    return (blocks,left);
  }
}.

lemma invalid_read xs available :
  hoare [Cursor.read :
    Cursor.rest = xs /\ Cursor.left = available /\
    (n = 0 \/ n <> Cursor.width \/ Cursor.left < n)
    ==> res = None /\ Cursor.rest = xs /\ Cursor.left = available].
proof. by proc; auto => /> /#. qed.

lemma valid_read xs w :
  hoare [Cursor.read :
    Cursor.rest = xs /\ Cursor.left = size xs /\ Cursor.width = w /\
    n = w /\ 0 < w <= size xs
    ==> res = Some (take w xs) /\ size (oget res) = w /\
        Cursor.rest = drop w xs /\ Cursor.left = size Cursor.rest /\
        oget res ++ Cursor.rest = xs].
proof.
by proc; auto => />; smt(size_take size_drop cat_take_drop).
qed.

lemma collect_ll : islossless Cursor.collect.
proof.
proc; while true (count-i).
+ by move=> z; inline Cursor.read; auto => /> /#.
by auto => /> /#.
qed.

lemma cursor_progress w n i (xs:int list) :
  0 < w => 0 <= i < n => size xs = w*n =>
  w <= size xs - w*i /\
  drop w (drop (w*i) xs) = drop (w*(i+1)) xs /\
  size xs - w*i - w = size xs - w*(i+1).
proof.
move=> ww [ip in_] len.
have nn : 0 <= w*i by apply mulr_ge0; smt().
have step : w*(i+1) = w + w*i by ring.
have le : w*(i+1) <= w*n by rewrite (ler_pmul2l _ ww); smt().
by rewrite drop_drop // 1:/# step; smt().
qed.

lemma cursor_model (w0 n:int) (t:int list) :
  0 < w0 => 0 <= n => size t = w0*n =>
  hoare [Cursor.collect : w = w0 /\ count = n /\ xs = t ==>
    res = (slices w0 n t,0) /\ Cursor.rest = [] /\ Cursor.width = w0].
proof.
move=> ww nn len; proc.
while (0 <= i <= n /\ w = w0 /\ count = n /\ Cursor.width = w0 /\
       Cursor.rest = drop (w0*i) t /\ Cursor.left = size t - w0*i /\
       blocks = slices w0 i t).
+ inline Cursor.read.
  auto => /> &hr ip le lt.
  have bound : 0 <= i{hr} < n by smt().
  have h := cursor_progress w0 n i{hr} t ww bound len.
  by rewrite slice_add //; smt().
auto => />.
have atzero : slices w0 0 t = [] by rewrite /slices mkseq0.
rewrite nn drop0 atzero /=.
move=> avail suffix blocks j endj [bound [-> [-> ->]]].
have -> : j = n by smt().
by rewrite -len drop_size.
qed.
