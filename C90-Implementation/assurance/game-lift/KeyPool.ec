(* Control model of ch_keygen on well-formed buffers and one profile. *)
require import AllCore Distr DList List Real StdOrder StdRing Pool.
import RealOrder RField.

type status = [ Success | Retry | Random | Internal ].
type tapeK.
op rngK : tapeK -> bool.
op actionK : tapeK -> bool.
op nonzeroK : tapeK -> bool.

op eligible (x:tapeK) = rngK x /\ actionK x /\ nonzeroK x.
op identityK (x:tapeK) = rngK x /\ actionK x /\ !nonzeroK x.
op faultK (x:tapeK) = rngK x /\ !actionK x.

op statusK (x y:tapeK) =
  if !rngK x \/ !rngK y then Random else
  if faultK x \/ (identityK x /\ faultK y) then Internal else
  if identityK x /\ identityK y then Retry else Success.

op selectedK (x y:tapeK) =
  if statusK x y = Success then Some (if eligible x then x else y) else None.

module Keys = {
  proc select(x y:tapeK) : status * tapeK option * int = {
    var i, raw, found, complete, take, ok, picked, live, ret;
    i <- 0;
    found <- false;
    complete <- true;
    live <- true;
    picked <- None;
    while (i < 2 /\ live) {
      raw <- if i = 0 then x else y;
      i <- i+1;
      live <- rngK raw;
      if (live) {
        ok <- actionK raw;
        complete <- complete /\ (found \/ ok);
        take <- !found /\ ok /\ nonzeroK raw;
        picked <- if take then Some raw else picked;
        found <- found \/ take;
      }
    }
    ret <- if !live then Random else if !complete then Internal else
             if found then Success else Retry;
    picked <- if live /\ complete /\ found then picked else None;
    return (ret, picked, i);
  }
}.

lemma key_model (a b:tapeK) :
  hoare [Keys.select : x = a /\ y = b ==>
     res = (statusK a b, selectedK a b, if rngK a then 2 else 1)].
proof.
proc; unroll 6; unroll 7; rcondf 8; first by auto => /> /#.
auto => />; rewrite /selectedK /statusK /eligible /identityK /faultK; smt().
qed.

lemma key_ll : islossless Keys.select.
proof.
proc; unroll 6; unroll 7; rcondf 8; first by auto => /> /#.
by islossless.
qed.

op key_result (s:status) (p:tapeK * tapeK) = statusK p.`1 p.`2 = s.
op key_win (test:tapeK -> bool) (p:tapeK * tapeK) =
  key_result Success p /\ test (oget (selectedK p.`1 p.`2)).

lemma key_picked x y :
  statusK x y = Success =>
  selectedK x y <> None /\ eligible (oget (selectedK x y)).
proof. by rewrite /selectedK /statusK /eligible /identityK /faultK; smt(). qed.

lemma key_partition x y :
  (statusK x y = Random <=> !(rngK x /\ rngK y)) /\
  (statusK x y = Internal <=> (faultK x /\ rngK y) \/ (identityK x /\ faultK y)) /\
  (statusK x y = Retry <=> identityK x /\ identityK y) /\
  (statusK x y = Success <=> (eligible x /\ rngK y) \/ (identityK x /\ eligible y)).
proof. by rewrite /statusK /eligible /identityK /faultK; smt(). qed.

lemma key_winE test x y :
  key_win test (x,y) <=>
   (predI eligible test x /\ rngK y) \/ (identityK x /\ predI eligible test y).
proof.
move: (key_partition x y); rewrite /key_win /key_result /selectedK /=.
by rewrite /eligible /identityK /faultK; smt().
qed.

lemma random_mass (d:tapeK distr) :
  is_lossless d => mu (d `*` d) (key_result Random) = 1%r - (mu d rngK)^2.
proof.
move=> ll.
rewrite (@mu_eq _ _ (predC (fun (p:tapeK * tapeK) => rngK p.`1 /\ rngK p.`2))).
+ by move=> [x y]; rewrite /key_result /predC /=; smt(key_partition).
by rewrite mu_not weight_dprod ll dprodE; ring.
qed.

lemma internal_mass (d:tapeK distr) :
  mu (d `*` d) (key_result Internal) =
  mu d faultK * mu d rngK + mu d identityK * mu d faultK.
proof.
pose a := fun (p:tapeK * tapeK) => faultK p.`1 /\ rngK p.`2.
pose b := fun (p:tapeK * tapeK) => identityK p.`1 /\ faultK p.`2.
rewrite (@mu_eq _ _ (predU a b)).
+ by move=> [x y]; rewrite /key_result /predU /a /b /=; smt(key_partition).
rewrite mu_disjointL; first by rewrite /a /b /identityK /faultK; smt().
by rewrite /a /b !dprodE.
qed.

lemma retry_mass (d:tapeK distr) :
  mu (d `*` d) (key_result Retry) = (mu d identityK)^2.
proof.
rewrite (@mu_eq _ _ (fun (p:tapeK * tapeK) => identityK p.`1 /\ identityK p.`2)).
+ by move=> [x y]; rewrite /key_result /=; smt(key_partition).
by rewrite dprodE; ring.
qed.

lemma key_event (d:tapeK distr) (test:tapeK -> bool) :
  mu (d `*` d) (key_win test) =
   (mu d rngK + mu d identityK) * mu d (predI eligible test).
proof.
pose a := fun (p:tapeK * tapeK) => predI eligible test p.`1 /\ rngK p.`2.
pose b := fun (p:tapeK * tapeK) => identityK p.`1 /\ predI eligible test p.`2.
rewrite (@mu_eq _ _ (predU a b)).
+ by move=> [x y]; rewrite /predU /a /b /= key_winE.
rewrite mu_disjointL; first by rewrite /a /b /predI /eligible /identityK; smt().
rewrite /a /b (dprodE (predI eligible test) rngK d d)
              (dprodE identityK (predI eligible test) d d).
by ring.
qed.

lemma key_mass (d:tapeK distr) :
  mu (d `*` d) (key_result Success) =
   (mu d rngK + mu d identityK) * mu d eligible.
proof.
have e : key_win predT = key_result Success by apply fun_ext => p.
have h : predI eligible predT = eligible by apply fun_ext.
by rewrite -e key_event h.
qed.

lemma key_law (d:tapeK distr) (test:tapeK -> bool) :
  mu (d `*` d) (key_win test) =
    mu (d `*` d) (key_result Success) * mu (dcond d eligible) test.
proof.
by rewrite key_event key_mass (event_scale d eligible test); ring.
qed.
