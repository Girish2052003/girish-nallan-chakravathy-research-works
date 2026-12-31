import Sound

/-! Concrete order certificates for the odd Chord moduli. The numbers
    and factor trees below are untrusted witness data. -/
namespace Chord.OrderCheck
open Chord.Certificates

set_option maxHeartbeats 6000000
set_option maxRecDepth 8192

def t128 : Tree := (.fork (.fork (.fork (.fork (.fork (.tip 197) (.tip 199)) (.fork (.tip 211) (.tip 223))) (.fork (.fork (.tip 227) (.tip 229)) (.fork (.tip 233) (.tip 239)))) (.fork (.fork (.fork (.tip 241) (.tip 251)) (.fork (.tip 257) (.tip 263))) (.fork (.fork (.tip 269) (.tip 271)) (.fork (.tip 277) (.tip 281))))) (.fork (.fork (.fork (.fork (.tip 283) (.tip 293)) (.fork (.tip 307) (.tip 311))) (.fork (.fork (.tip 313) (.tip 317)) (.fork (.tip 331) (.tip 337)))) (.fork (.fork (.fork (.tip 347) (.tip 349)) (.fork (.tip 353) (.tip 359))) (.fork (.fork (.tip 367) (.tip 373)) (.fork (.tip 379) (.tip 701))))))
def z128 : Raw := (2249273411183115459763466130369286341311122287673914552724862439284551967983362358104404077306218350698693291110933281946025610896915551533474744301838446969,1534614346976500708045024259207228694266399289210915418365659362929088791697134374377643273983392714997346314422374723888742220498215846481631985888750528276)

theorem check128 : check (modulus factors128) t128 z128 = true := by decide +kernel
theorem p128 : Prime (modulus factors128) := sound check128

#print axioms check128
#print axioms p128

def t192 : Tree := (.fork (.fork (.fork (.fork (.fork (.tip 283) (.tip 293)) (.fork (.tip 307) (.fork (.tip 311) (.tip 313)))) (.fork (.fork (.tip 317) (.fork (.tip 331) (.tip 337))) (.fork (.tip 347) (.fork (.tip 349) (.tip 353))))) (.fork (.fork (.fork (.tip 359) (.tip 367)) (.fork (.tip 373) (.fork (.tip 379) (.tip 383)))) (.fork (.fork (.tip 389) (.fork (.tip 397) (.tip 401))) (.fork (.tip 409) (.fork (.tip 419) (.tip 421)))))) (.fork (.fork (.fork (.fork (.tip 431) (.tip 433)) (.fork (.tip 439) (.fork (.tip 443) (.tip 449)))) (.fork (.fork (.tip 457) (.fork (.tip 461) (.tip 463))) (.fork (.tip 467) (.fork (.tip 479) (.tip 487))))) (.fork (.fork (.fork (.tip 491) (.fork (.tip 499) (.tip 503))) (.fork (.tip 509) (.fork (.tip 521) (.tip 523)))) (.fork (.fork (.tip 541) (.fork (.tip 547) (.tip 557))) (.fork (.tip 563) (.fork (.tip 569) (.tip 607)))))))
def z192 : Raw := (278185952666995740730382189592124544297082766915828326794188435119724264107010634634628405685621784258380112451750075160225227577045215466725863098172354685987198570832077555109025069196310466962791388249248744298627599867525058802431,287849018051930904235848067840422388093822782815680167976562688475585609673270638907021825334611031477152663605262048280548772489828187052427746542771779578973158652656040703043545911888508891966384277174954724343886936243428274841662)

theorem check192 : check (modulus factors192) t192 z192 = true := by decide +kernel
theorem p192 : Prime (modulus factors192) := sound check192

#print axioms check192
#print axioms p192

def t256 : Tree := (.fork (.fork (.fork (.fork (.fork (.tip 383) (.fork (.tip 389) (.tip 397))) (.fork (.fork (.tip 401) (.tip 409)) (.fork (.tip 419) (.tip 421)))) (.fork (.fork (.tip 431) (.fork (.tip 433) (.tip 439))) (.fork (.fork (.tip 443) (.tip 449)) (.fork (.tip 457) (.tip 461))))) (.fork (.fork (.fork (.tip 463) (.fork (.tip 467) (.tip 479))) (.fork (.fork (.tip 487) (.tip 491)) (.fork (.tip 499) (.tip 503)))) (.fork (.fork (.tip 509) (.fork (.tip 521) (.tip 523))) (.fork (.fork (.tip 541) (.tip 547)) (.fork (.tip 557) (.tip 563)))))) (.fork (.fork (.fork (.fork (.tip 569) (.fork (.tip 571) (.tip 577))) (.fork (.fork (.tip 587) (.tip 593)) (.fork (.tip 599) (.tip 601)))) (.fork (.fork (.tip 607) (.fork (.tip 613) (.tip 617))) (.fork (.fork (.tip 619) (.tip 631)) (.fork (.tip 641) (.tip 643))))) (.fork (.fork (.fork (.tip 647) (.fork (.tip 653) (.tip 659))) (.fork (.fork (.tip 661) (.tip 673)) (.fork (.tip 677) (.tip 683)))) (.fork (.fork (.fork (.tip 691) (.tip 701)) (.fork (.tip 709) (.tip 719))) (.fork (.fork (.tip 727) (.tip 733)) (.fork (.tip 739) (.tip 911)))))))
def z256 : Raw := (850132168491888785951664281520183804048609865258474920819095639036091985525515010059828995031910100363196127132714362646114429610559501679744676112978664616089518322856531463003731202052612203666614347210398382472757499256139285305173224269924401864086240318280468245961825449103092588234005907677582421306104,4988484508591592732464639878736516211999041901506421987275179926547079693897957458017954607033378543457618445778878538935711893490397291346603079202233766632616330111232941744954241731793290364095361800319173377205549638944149244356080484915265441786205533737057759841395777007627961593771992295541577090221900)

theorem check256 : check (modulus factors256) t256 z256 = true := by decide +kernel
theorem p256 : Prime (modulus factors256) := sound check256

#print axioms check256
#print axioms p256

end Chord.OrderCheck
