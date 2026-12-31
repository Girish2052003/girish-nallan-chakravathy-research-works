"""Rebuild the review note with ReportLab 4.4.9 and Debian fonts-dejavu-core."""
from pathlib import Path
import os
from reportlab.lib.colors import HexColor
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import Paragraph

ROOT = Path(__file__).resolve().parent
FONT = Path(os.environ.get("DEJAVU_DIR", "/usr/share/fonts/truetype/dejavu"))
for name, suffix in (("Serif", "Serif"), ("Sans", "Sans"), ("Bold", "Sans-Bold")):
    pdfmetrics.registerFont(TTFont(name, str(FONT / f"DejaVu{suffix}.ttf")))
pdfmetrics.registerFontFamily("Sans", normal="Sans", bold="Bold")
pdfmetrics.registerFontFamily("Serif", normal="Serif", bold="Bold")

ink, muted, accent, tint, pale = map(HexColor,
    ("#172F3A", "#415D68", "#006A66", "#E6F3F0", "#E1E9EB"))
W, H, L = 595, 842, 49
D = W - 2*L
pdf = canvas.Canvas(str(ROOT / "Chord-v1-review.pdf"), pagesize=(W,H), invariant=1)
pdf.setTitle("SG-DIFRA Chord KEM v1 | Mathematical and implementation evidence")
pdf.setAuthor("SG-DIFRA Chord research project")
base = "https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/"
pkg = base + "tree/main/C90-Implementation/"
spec = base + "blob/8a3a58dc89c068ab807da6901300ffc2d54de6c1/research-isogenies/round18/"

def write(x, y, s, font="Sans", size=10, color=ink):
    pdf.setFillColor(color)
    pdf.setFont(font,size)
    pdf.drawString(x,y,s)

def rule(y):
    pdf.setStrokeColor(pale)
    pdf.setLineWidth(.9)
    pdf.line(L,y,W-L,y)

def begin(page, section, title):
    global y
    write(L,802,"SG-DIFRA     /     CHORD KEM     /     V1","Bold",8.6,accent)
    write(W-149,802,"RESEARCH  NOTE","Bold",8.6,muted)
    rule(790)
    write(L,757,f"{page:02d}    {section.upper()}","Bold",9,accent)
    write(L,718,title,"Serif",23)
    y = 697
    rule(51)
    write(L,32,"Reconstructed C90 release    /    External review requested","Sans",8.4,muted)
    write(W-82,32,f"{page}   /   5","Bold",8.4,accent)

def end():
    if y < 53:
        raise ValueError(f"Page {pdf.getPageNumber()} overflows at {y}")
    print(f"Page {pdf.getPageNumber()} ends at {y:.1f}")
    pdf.showPage()

def body(s, size=10.4, lead=15.4, gap=10):
    global y
    p=Paragraph(s, ParagraphStyle("body",fontName="Sans",fontSize=size,leading=lead,
        textColor=ink,splitLongWords=False,spaceBefore=0,spaceAfter=0))
    _,h=p.wrap(D,800)
    y-=h
    p.drawOn(pdf,L,y)
    y-=gap

def heading(s):
    global y
    y-=18
    write(L,y,s,"Bold",12.3,accent)
    y-=10

def formula(text, size=13):
    global y
    if pdfmetrics.stringWidth(text,"Serif",size)>D-25:
        raise ValueError("Formula too wide")
    pdf.setFillColor(tint)
    pdf.roundRect(L,y-37,D,36,4,fill=1,stroke=0)
    write(L+12,y-24,text,"Serif",size)
    y-=49

def table(cols, rows):
    global y
    for i, row in enumerate(rows):
        if i==0:
            pdf.setFillColor(tint)
            pdf.rect(L,y-24,D,24,stroke=0,fill=1)
        for ofs,t in zip(cols,row):
            write(L+8+ofs,y-16,t,"Bold" if not i else "Sans",9.0,accent if not i else ink)
        y-=24
        rule(y)
    y-=10

def ref(label,url):
    global y
    write(L,y-11,label,"Sans",9.2,accent)
    pdf.linkURL(url,(L,y-14,L+pdfmetrics.stringWidth(label,"Sans",9.2),y+1),relative=0)
    y-=17

begin(1,"Abstract and scope","SG-DIFRA Chord KEM v1")
body("Mathematical agreement and implementation evidence for a bounded C90 research candidate",13,19,14)
body("Chord encodes one folded coefficient per public key. Two private evaluation routes produce the same ordered pair of digits under the action and twist laws. Translating a message by this pair gives an invertible operation. Deterministic re-encryption then defines an exact acceptance rule.")
heading("What the evidence establishes")
body("Lean checks the folding, agreement, inversion and acceptance theorems under their stated hypotheses. Separate kernel-checked certificates prove primality of the three exact field moduli. A bounded C90 implementation matches all three published exchanges byte for byte. The executable checks cover selected inputs and machine models.")
table([0,72,168,263,368],[
    ["Profile","Public key","Secret key","Ciphertext","Shared key"],
    ["128","65 bytes","38 bytes","250 bytes","32 bytes"],
    ["192","97 bytes","52 bytes","374 bytes","32 bytes"],
    ["256","129 bytes","66 bytes","498 bytes","32 bytes"]])
body("The profile is agreed separately. The labels identify research targets. No concrete security level follows from these lengths.")
heading("Publication status")
body("This replacement note describes a reconstruction. The earlier archive was unavailable. Two C files match recorded source digests. The remaining files, proof scripts and test results must be evaluated using this revision’s evidence. Independent review is pending.")
body("<b>Research use only.</b> The computational premise is unestablished. Universal completion, full C-to-Lean equivalence, memory safety and constant-time execution remain open.")
ref("Repository and reproduction instructions",pkg)
ref("Published v1 specification and wire format",spec+"CHORD.md")
end()

begin(2,"Mathematical model","What the folded pair preserves")
body("Fix an odd prime p and set B = (p + 1)/2. Represent each field element by its integer in [0, p). Write F(x) for the lesser of the representatives of x and −x. Then F(x) lies in [0, B). Two values fold to the same digit precisely when they differ by a sign.")
heading("Theorem 1   /   Orbit classification")
formula("C(u, v) = ( F((u + v)/2),  F((u − v)/2) )")
body("Before folding, addition and subtraction recover the original endpoints from the midpoint and half-difference. Swapping the endpoints changes the sign of the second new coordinate. Simultaneous negation changes both signs. These transformations generate all independent sign choices after the change of coordinates.")
body("Consequently, two formal endpoint pairs have equal ordered labels exactly when they differ by interchange, simultaneous negation or their composition. Every digit pair occurs by lifting its representatives and applying the inverse map. The statement includes zero coordinates. It makes no uniformity claim about generated curves.")
heading("Theorem 2   /   The parties agree")
body("For the additive action write A(g) for evaluation at the base. Assume composition and A(−g) = −A(g). For recipient a and sender b put u = A(a + b) and v = A(a − b). The public coefficients are U = F(A(a)) and V = F(A(b)).")
table([0,165,325],[
    ["Route","Positive representative","Negative representative"],
    ["Sender using U","(u, v)","(−v, −u)"],
    ["Recipient using V","(u, v)","(v, u)"]])
body("The sender negates the second evaluation. Each entry then lies in one orbit of Theorem 1, so both sides obtain T = C(u, v). The order matters because negating only one endpoint exchanges the two output digits.")
ref("Lean definitions and theorems T1–T4",pkg+"assurance/standalone/Chord.lean")
ref("Action assumptions and written agreement proof",spec+"CHORD_PROOFS.md")
end()

begin(3,"Wire and control flow","From agreement to acceptance")
body("Let the message space be two digits modulo B. With the shared pair T fixed, translation m ↦ m + T is bijective. Subtraction is its inverse. Neither step needs the folded base B to be prime.")
heading("Canonical encoding")
body("Let r be the s-bit salt, V the folded ephemeral coefficient, and (D₀,D₁) the translated message. The ciphertext is the fixed-width big-endian representation of")
formula("N = ((r B + V) B + D₀) B + D₁,     0 ≤ N < 2ˢ B³")
body("Three divisions by B recover D₁, D₀ and V in that order. The remaining quotient is the salt. The parser checks length, the salt bound and the sender coefficient. The portable implementation computes these divisions by processing each input bit with one conditional subtraction.")
heading("Theorem 3   /   The acceptance rule")
body("Fix the recipient and deterministic coin function G. For every message, the honest parser preserves the emitted packet, so private recovery is a left inverse of encryption. In particular two distinct messages cannot give the same deterministic ciphertext. If a candidate key is returned, the comparison has matched the entire re-encryption of a recovered message. Conversely, for an honest emission recovery gives the original message and comparison succeeds.")
body("The H transcript derives the key. G and H use distinct purpose bytes and bind the profile, recipient public key and encoded message. The word-level SHAKE lemmas concern representation and operations. They do not model an ideal random oracle.")
heading("Bounded variant")
body("The C implementation uses two key draws, 256 candidate messages and 56 action rounds. A required arithmetic failure can prevent agreement. The bounded composition theorem explicitly requires successful receiver operations. Exhausted sampling and local failures have distinct return codes.")
ref("Lean byte-accumulator and parsing proofs",pkg+"assurance/codec")
ref("Bounded selection, acceptance and failure semantics",pkg+"c90/verification/control")
end()

begin(4,"Reproducibility","Evidence from the C90 build")
body("The library contains no external cryptographic dependency. It uses Montgomery arithmetic, two 32-bit halves per SHAKE lane and a caller-provided entropy interface. The arithmetic tests use both 16-bit and 32-bit limb configurations.")
heading("Published fixtures")
body("For each research profile, the harness supplies the public test tape and message, generates a keypair, encapsulates and decapsulates. It checks every encoded byte against the reference JSON files. All three profiles matched. Repeating the same tape in each pool makes these deterministic tests independent of the operating system’s entropy source.")
heading("Small-field coverage")
table([0,242,358],[
    ["Test over the field of order 419","Per limb width","Domain"],
    ["Membership decisions","419","All coefficients"],
    ["Action results","110,592","27 × 4,096"],
    ["In-place scalar comparisons","9,107,280","417 × 420 × 26 × 2"]])
body("The action oracle uses independent affine Vélu sums. The scalar checks vary curve, input, scalar and representation. These results concern the small field. The larger profiles have individual known-answer tests.")
heading("From execution to a witness")
body("Instrumented public test runs recorded 33 action calls in 4,224 batches. Across 68,508 visits, each observation records whether a step was eligible. The evidence includes checks of selected coordinates and batch normalization. A finite record says nothing about the frequency of completion on other tapes.")
heading("What to repeat")
body("Regenerate the test headers from the Round 18 files, check the single-file build against the modular sources, run both arithmetic configurations, then replay each Lean package. Review all explicit hypotheses and tool assumptions before interpreting a successful check.")
ref("Test logs and reproduction commands",pkg+"evidence")
ref("Encoded context records and arithmetic lemmas",pkg+"c90/verification/arithmetic")
end()

begin(5,"Conditional claims","Security and independent review")
body("The written argument concerns a single honest recipient. The challenge contains an honest ciphertext and either its derived key or an independent uniform 32-byte string. Advantage is absolute guessing bias above one half. Chosen-ciphertext queries are classical and exclude the challenge.")
heading("Premises of the reduction")
body("The computational premise concerns the ordered folded chord of the actual generated recipient and sender vectors. It is an assumption on that distribution. The proof also requires independent ideal functions G and H, the specified randomized-encryption one-way and spread bounds, correct oracle accounting and the cited explicit-rejection transform.")
body("In the quantum random-oracle model the named functions may be queried in superposition. The decapsulation interface remains classical. The numerical reductions in the written argument have not been independently mechanized. The model supplies no proof of security for a concrete SHAKE256 implementation.")
heading("Questions for a reviewer")
body("<b>1.</b> Do the actual projective updates instantiate the abstract signed action for all admitted inputs, including exceptional cases and curve validation?")
body("<b>2.</b> What distribution is induced by finite sampling, action failures and any retries? Which failure events are observable in the intended API?")
body("<b>3.</b> Do the external transformation’s hypotheses, query conventions and resource costs apply to exactly that experiment?")
body("<b>4.</b> What C semantics, compiler, hardware and leakage assumptions would be necessary to promote the scoped checks to a whole-program claim?")
heading("Selected sources")
ref("Castryck et al.   /   CSIDH, the underlying action","https://joostrenes.nl/publications/csidh.pdf")
ref("Chalcraft and Fryers   /   Kummer structures","https://arxiv.org/abs/0806.0409")
ref("Hövelmanns, Hülsing and Majenz   /   Failing gracefully","https://arxiv.org/abs/2203.10182")
ref("Chord v1   /   Assumption register and review boundaries",pkg+"ASSUMPTIONS.md")
end()
pdf.save()
