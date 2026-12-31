(* Exact successful message law, including a callback failure after selection. *)
require import AllCore Distr DList List Real StdOrder StdRing Pool KeyPool Callback MessagePool.
import RealOrder RField.

op message_result s xs = statusM xs = s.
op message_win test xs = message_result Success xs /\ test (oget (selectedM xs)).
op valid_law (d:tapeM distr) = dcond (dcond d rngM) validM.

lemma no_read_error xs :
  all rngM xs => reads xs = size xs.
proof.
elim: xs => // x xs ih /=; move=> [ok live].
by rewrite ok (ih live).
qed.

lemma read_error xs :
  !all rngM xs => reads xs = find (predC rngM) xs + 1.
proof.
elim: xs => //= x xs ih; rewrite /predC /=.
case: (rngM x) => //=.
by move=> _ err; move: (ih err); rewrite /predC; smt().
qed.

lemma message_status xs :
  (statusM xs = Random <=> !all rngM xs) /\
  (statusM xs = Retry <=> all rngM xs /\ select_first validM xs = None) /\
  (statusM xs = Success <=> all rngM xs /\ select_first validM xs <> None) /\
  statusM xs <> Internal.
proof. by rewrite /statusM; smt(). qed.

lemma message_event test xs :
  message_win test xs = predI (all rngM) (wins validM test) xs.
proof. by rewrite /message_win /message_result /selectedM /predI /wins; smt(message_status). qed.

lemma message_random (d:tapeM distr) (n:int) :
  is_lossless d => 0 <= n =>
  mu (dlist d n) (message_result Random) = 1%r - (mu d rngM)^n.
proof.
move=> ll nn.
rewrite (@mu_eq _ _ (predC (all rngM))).
+ by move=> xs; rewrite /message_result /predC; smt(message_status).
by rewrite mu_not (dlist_ll _ _ ll) (all_mass _ _ _ nn).
qed.

lemma message_retry (d:tapeM distr) (n:int) :
  0 <= n => 0%r < mu d rngM =>
  mu (dlist d n) (message_result Retry) =
   (mu d rngM)^n * (1%r - mu (dcond d rngM) validM)^n.
proof.
move=> nn pos.
rewrite (@mu_eq _ _ (predI (all rngM) (fun xs => select_first validM xs = None))).
+ by move=> xs; rewrite /message_result /predI; smt(message_status).
by rewrite event_scale (all_mass _ _ _ nn) (condition_tape _ _ _ nn)
           (all_miss_mass _ _ _ (dcond_ll d rngM pos) nn).
qed.

lemma message_mass (d:tapeM distr) (n:int) :
  0 <= n => 0%r < mu d rngM =>
  mu (dlist d n) (message_result Success) =
   (mu d rngM)^n * chance (dcond d rngM) validM n.
proof.
move=> nn pos.
rewrite (@mu_eq _ _ (predI (all rngM) (wins validM predT))).
+ by move=> xs; rewrite /message_result /predI /wins /predT; smt(message_status).
by rewrite event_scale (all_mass _ _ _ nn) (condition_tape _ _ _ nn)
           (success_mass _ _ _ (dcond_ll d rngM pos) nn).
qed.

lemma message_law (d:tapeM distr) (test:tapeM -> bool) (n:int) :
  0 <= n => 0%r < mu d rngM =>
  mu (dlist d n) (message_win test) =
    mu (dlist d n) (message_result Success) * mu (valid_law d) test.
proof.
move=> nn pos; rewrite (message_mass _ _ nn pos).
rewrite (@mu_eq _ _ (predI (all rngM) (wins validM test))); first by apply message_event.
by apply callback_mass.
qed.
