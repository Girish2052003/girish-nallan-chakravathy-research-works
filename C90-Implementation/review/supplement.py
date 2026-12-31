"""Build the verification supplement with ReportLab 4.4.9."""
from pathlib import Path
import os

from reportlab.lib.colors import HexColor
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from reportlab.platypus import Paragraph

root = Path(__file__).resolve().parent
font = Path(os.environ.get("DEJAVU_DIR", "/usr/share/fonts/truetype/dejavu"))
for k, path in (("Serif", "Serif"), ("Sans", "Sans"), ("Bold", "Sans-Bold")):
    pdfmetrics.registerFont(TTFont(k, str(font / f"DejaVu{path}.ttf")))
pdfmetrics.registerFontFamily("Sans", normal="Sans", bold="Bold")
dark, accent, gray, line, white = map(HexColor,
    ("#172F3A", "#006A66", "#415D68", "#D8E9E6", "#FFFFFF"))
w, h, m, inner = 595, 842, 49, 497
pdf = canvas.Canvas(str(root / "Chord-v1-supplement.pdf"), pagesize=(w,h), invariant=1)
pdf.setAuthor("SG-DIFRA Chord research project")
pdf.setTitle("SG-DIFRA Chord KEM v1 | Verification supplement")
repo = "https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/"
pkg = repo + "tree/main/C90-Implementation/"
blob = repo + "blob/main/C90-Implementation/"


def put(x, baseline, text, family="Sans", size=10, color=dark, limit=inner):
    width = pdfmetrics.stringWidth(text, family, size)
    if width > limit:
        raise ValueError(f"{text} requires {width} points")
    pdf.setFillColor(color)
    pdf.setFont(family, size)
    pdf.drawString(x, baseline, text)
    return width


def rule(at):
    pdf.setLineWidth(0.7)
    pdf.setStrokeColor(line)
    pdf.line(m, at, w-m, at)


def begin(label, title):
    global y
    page = pdf.getPageNumber()
    pdf.bookmarkPage(str(page))
    pdf.addOutlineEntry(title, str(page))
    put(m, 801, "SG-DIFRA    /    CHORD KEM    /    V1", "Bold", 8.5, accent)
    put(393, 801, "VERIFICATION SUPPLEMENT", "Bold", 8.5, gray)
    rule(789)
    put(m, 760, f"{page:02d}    {label.upper()}", "Bold", 9.0, accent)
    put(m, 724, title, "Serif", 23.0)
    rule(55)
    put(m, 34, "Experimental candidate    /    Single recipient    /    C90 reconstruction", "Sans", 8.4, gray)
    put(515, 34, f"{page}   /   4", "Bold", 8.5, accent)
    y = 702


def body(text, size=10.4, leading=15.0):
    global y
    p = Paragraph(text, ParagraphStyle("text", fontName="Sans", fontSize=size,
        leading=leading, textColor=dark, splitLongWords=False))
    _, ht = p.wrap(inner, h)
    y -= ht
    p.drawOn(pdf, m, y)
    y -= 11


def section(text):
    global y
    y -= 17
    put(m, y, text, "Bold", 12.0, accent)
    y -= 9


def formula(s, size=12.4):
    global y
    pdf.setFillColor(line)
    pdf.roundRect(m, y-35, inner, 35, 3.5, fill=1, stroke=0)
    put(m+12, y-23, s, "Serif", size, limit=inner-24)
    y -= 47


def rows(content, offsets):
    global y
    for j, row in enumerate(content):
        if j == 0:
            pdf.setFillColor(accent)
            pdf.rect(m,y-23,inner,23,fill=1,stroke=0)
        for t, left, right in zip(row, offsets, offsets[1:]+[inner]):
            put(m+left+7,y-15,t,"Bold" if j == 0 else "Sans",9.1,
                white if j == 0 else dark,limit=right-left-10)
        y -= 23
        rule(y)
    y -= 10


def end(links):
    x = m
    if y < 102:
        raise ValueError(f"Page {pdf.getPageNumber()} text ends at {y}")
    for label, path in links:
        width = put(x, 76, label, "Bold", 8.6, accent, w-m-x)
        url = (blob if path.endswith((".md", ".txt", ".ec", ".lean")) else pkg) + path
        pdf.linkURL(url,(x,73,x+width,86),relative=0)
        x += width+22
    print(f"Page {pdf.getPageNumber()} body ends at {y:.1f}")
    pdf.showPage()


begin("Research status", "What the checked results establish")
body("This supplement accompanies the five-page Chord v1 review note. It covers the bounded C90 implementation, its optional checked interface and the mathematical and program proofs added since the baseline.",11.5,16.3)
rows([
    ["Profile", "Public key", "Secret key", "Ciphertext", "Shared key"],
    ["128", "65 bytes", "38 bytes", "250 bytes", "32 bytes"],
    ["192", "97 bytes", "52 bytes", "374 bytes", "32 bytes"],
    ["256", "129 bytes", "66 bytes", "498 bytes", "32 bytes"]], [0,78,180,285,395])
body("All four byte strings match the published deterministic fixtures for each profile. The checked interface also succeeds with a usable recipient only on draw two and a usable message only on draw 256. The profile numbers are research targets.")
section("Three kinds of evidence")
body("<b>Mathematics.</b> Lean checks statements about explicitly defined operations. The theorem arguments show where the model needs a group law, a valid input, a successful computation or a distributional assumption.")
body("<b>Source and object code.</b> CBMC checks C operations within specified input and call contracts. Frama-C Eva checks possible run-time errors at selected program boundaries. The optimized trace analysis concerns two particular compiler outputs.")
body("<b>Security games.</b> EasyCrypt checks classical observation bounds. Lean checks finite counting and substitutions into conditional reduction inequalities. No result establishes the underlying computational premise or a concrete bit strength.")
section("Small-field comparisons")
body("At p = 419 the C ladder is compared with affine arithmetic for 417 coefficients, 420 inputs including infinity, 26 scalars and two point representations, on both limb widths. Separate action comparisons cover 4,096 signed tapes on each of 27 admissible coefficients.")
section("Reproduction boundary")
body("This is a reconstruction. Two of eight historical implementation files have matching prior digests. The remaining originals and the old proof archive could not be compared byte for byte. The repository separately records surviving digests, the new sources and the conditions for repeating each check.")
end([("Source history","RECOVERY.md"),("Current inventory","evidence/inventory.txt"),
     ("Fixtures","evidence/README.md"),("Assumptions","ASSUMPTIONS.md")])

begin("Functional correctness", "From field digits to a shared result")
section("Arithmetic and translation")
body("Let p be the field modulus, B the limb radix, n the active limb count and R = Bⁿ. For valid inputs the Lean multiplication model proves a canonical result z satisfying")
formula("0 ≤ z < p                 Rz ≡ xy   (mod p)")
body("The model tracks carries, the digit removed at each Montgomery iteration and the final reduction. Inversion and the square test use the verified profile primes. The field bridge relates these arrays to modular coefficients and to the two folded message digits.")
body("Under agreement of each required action with the abstract action, sender and recipient obtain identical full-capacity pad arrays. Translation and its inverse restore both input arrays exactly. These hypotheses concern actual coefficients, including the sign choices on the two routes.")
formula("T = ( F((u + v)/2), F((u − v)/2) )")
body("Here u and v are the two action coefficients. Halving takes place in the field. F picks the smaller nonnegative representative of a value and its negative. Each folded digit is then translated separately modulo (p + 1)/2.")
section("Public order validation")
body("Put p + 1 = 4 ∏ q over the profile’s distinct odd primes. A successful leaf supplies a nonzero point killed by its prime. The two affine charts give a total order of 2(p + 1) across the curve and twist. Each witnessed prime therefore divides both orders.")
formula("D² > 4p           and           ( #E − (p + 1) )² ≤ 4p")
body("Here D is the product of the recorded primes and #E is the curve order. The gap is divisible by D and smaller than D in absolute value, forcing it to vanish. The proof covers right-first recursion, prior marks, rejection at a failed order test and early acceptance.")
body("Completeness uses the existence of prime-order points, representatives up to sign and the exclusion of coordinates killed by four. The affine argument retains group, chart, doubling, discriminant and Hasse hypotheses. Applying it to C still requires correct projective arithmetic and correspondence of the concrete scan.")
end([("Limb model","c90/verification/limbs"),("Field bridge","c90/verification/zmod"),
     ("Order proof","c90/verification/validation"),("Affine charts","c90/verification/geometry")])


begin("Confidentiality", "A bound for the classical experiment")
body("The observer receives a recipient public key and can request the challenge once at a time of its choosing. Repeated requests reveal the same challenge. A fair bit selects the real shared key or an independent one. Bias is the absolute distance of the success probability from one half.")
section("Which observations can change")
body("G and H are available before and after the reveal. In chosen-ciphertext mode the oracle checks the full re-encryption and excludes the challenge after its reveal. Before the reveal a matching ciphertext can still be submitted. In chosen-plaintext mode all decapsulation requests return rejection.")
body("Let d be the probability of a direct H query at the challenge message, and e the probability of a pre-reveal decapsulation query at its ciphertext. Both probabilities are in the independent-key game. Let ε₁ and ε₀ be the exception probabilities in two couplings of bounded and ideal executions, one for each bit value.")
formula("Bounded guessing bias   ≤   (d + e + ε₁ + ε₀) / 2")
body("The event e is absent in chosen-plaintext mode. The couplings must have the stated marginals and agree outside the exceptions. The result leaves their construction and the probabilities d, e, ε₁ and ε₀ open for the implementation.")
body("A second proof allows private setup failure and rejection on receiver failure. The early event then requires a successful checked recovery of the challenge message. Both gates must be independent of H and the displayed key.")
section("An exact term for sampling alone")
body("Suppose recipient and message tapes are independent and uniform, arithmetic always completes and pool exhaustion returns a distinct abort. Let z be the identity probability for one recipient tape and r the probability all 256 masked messages are outside the allowed domain. The distance from ideal conditioned sampling is")
formula("1 − (1 − z²)(1 − r)")
body("This quantity excludes entropy and action failures. The separate spread proof assumes an ideal-class interpretation, splitting and a free oriented action. Neither this term nor the classical game proves a quantum random-oracle reduction.")
end([("EasyCrypt","assurance/easycrypt"),("Distributions","assurance/distributions"),
     ("Spread","assurance/spread-certificate"),("Game conventions","SECURITY_GAMES.md")])

begin("Implementation", "Where correspondence still matters")
section("Failure handling")
body("A failed initialization leaves existing buffers untouched in the core API. After initialization each present output of the expected length is cleared independently. The optional checked interface instead clears the full writable destination on any reported failure and exposes a single success bit. Unused tails are zero.")
body("The argument checks cover arbitrary profile numbers and lengths in the modeled layouts. The dispatch checks use symbolic helper results and compare every returned byte with the expected decision. They assume the indicated memory objects and call effects.")
section("A case study in combining tools")
body("The sampler must select the first usable message and still process later requests. Any failed entropy call takes precedence. The source check examines an arbitrary one of the 256 positions. It checks initialization, the top-byte mask, the comparison, byte selection, and the callback and decode branches.")
body("Lean then proves that the step preserves the admissible states and yields the specified selection and call count over a complete tape. Relating the source check to that step specification is a manual correspondence argument. The artifact records both the successful checks and a resource limit encountered in a larger solver experiment.")
section("Trace model and external review")
body("For the two optimized x86-64 builds the certificates model branch and address observations across nested calls. Their interpretation requires faithful extraction, the stated public inputs, valid storage and call contracts. This does not certify the linked application or hardware timing.")
body("The model covers the five core translation units on x86-64 with 16-bit and 32-bit limbs at the O3 optimization level. The checked interface has a separate loop proof. Changing the compiler, options, target or calling conventions requires a fresh review.")
section("Review priorities")
body("Independent review should examine the concrete action, exceptional cases, failure distributions, oracle conventions and remaining C and machine assumptions. A clean replay is evidence about those particular statements. It cannot confer external approval or production readiness.")
end([("API guards","c90/verification/guards"),("Sampler","c90/verification/framing"),
     ("Traces","c90/verification/trace"),("Reproduction","REPLAY.md")])
pdf.save()
