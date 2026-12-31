import Checked32
import Checked16

/-! The additional ch_add call made by ch_init uses the same context
while the latter is being populated. This call precedes return to its
API wrapper, so it uses the initializer's reverse-preservation proof. -/
namespace Chord.C90.Trace.Reads

theorem addition_during_setup_32 :
    Settled settled_words_32_regions fetch_ch_add_32 [⟨0,0x5bc⟩] images_32
      (fun a => a.cfg.words) :=
  settled settled_words_32_stable (List.mem_cons_self ..) (by decide +kernel) _ _

theorem addition_during_setup_16 :
    Settled settled_words_16_regions fetch_ch_add_16 [⟨0,0x6fc⟩] images_16
      (fun a => a.cfg.words) :=
  settled settled_words_16_stable (List.mem_cons_self ..) (by decide +kernel) _ _

#print axioms addition_during_setup_32
#print axioms addition_during_setup_16
end Chord.C90.Trace.Reads
