# SG-DIFRA Chord KEM v1

**Experimental candidate. Do not use for real secrets.** Chord has a mathematical agreement proof and conditional single-recipient IND-CPA and IND-CCA bounds. The computational premise is unverified. The three labels are research targets. They carry no certified bit strength.

[Mathematical problem and proofs](CHORD_PROOFS.md) · [Measured results and reproduction](CHORD_VERIFICATION.md) · [Python implementation](chord_kem.py)

## What changes from Cycle

[Cycle](README.md) publishes two sign classes and evaluates a polynomial built from a rectangle of four cells. Chord publishes **one** sign class and uses **one** cell. It keeps two values, the folded midpoint and the folded half-difference. Together these preserve the two original field values up to exactly the sign and order changes forced by the public keys. This gives a different prediction problem and a direct conditional link to the generated group action.

| Profile | Public key | Private key | Ciphertext | Shared key | Cycle public / private / ciphertext |
|---:|---:|---:|---:|---:|---:|
| 128 | 65 B | 38 B | 250 B | 32 B | 130 / 75 / 259 B |
| 192 | 97 B | 52 B | 374 B | 32 B | 194 / 104 / 388 B |
| 256 | 129 B | 66 B | 498 B | 32 B | 258 / 131 / 515 B |

These are serialized sizes with the profile agreed separately. The comparison measures space only. The schemes have distinct domains, formats and security premises. Never reuse their private material.

## Try it

From the repository root with Python 3.10 or later, run a fresh exchange. The example prints only the profile, agreement result, sizes and elapsed time.

```sh
python3 research-isogenies/round18/chord_demo.py 128
```

Use 192 or 256 to change the profile. Omit the label to run all three. The implementation uses only the Python standard library. In the Round 18 directory the API is

```python
from chord_kem import ChordKEM

kem = ChordKEM(192)
pk, sk = kem.keygen()
ct, sender_key = kem.encaps(pk)
recipient_key = kem.decaps(sk, ct)
if recipient_key is None or recipient_key != sender_key:
    raise RuntimeError("exchange failed")
```

## Parameters and bytes

Use the prime lists in the [Round 18 profile table](SPEC.md#profiles) and the [certified arithmetic](ARITHMETIC.md). Write $t$ for the label, $n$ for the prime count, $p=4\prod_i\ell_i-1$ and $B=(p+1)/2$. Use $s=4t+1-n$ public salt bits. For a positive limit $L>1$, let $W(L)$ be the whole bytes needed for $L-1$. Encode $0\le x<L$ as $[x]_L$ in exactly $W(L)$ unsigned big-endian bytes. Reject other lengths and values at or above $L$. Keep leading zeroes.

| $t$ | $n$ | $s$ | $W(B)$ | $W(16^n)$ | $W(B^2)$ | $W(16^n2^s)$ | $W(2^sB^3)$ |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 128 | 75 | 438 | 65 | 38 | 130 | 93 | 250 |
| 192 | 104 | 665 | 97 | 52 | 194 | 136 | 374 |
| 256 | 131 | 894 | 129 | 66 | 258 | 178 | 498 |

A tape is an integer below $16^n$. Read exactly $n$ hexadecimal digits from most significant to least, including leading zero digits. Subtract eight from each digit to get an exponent in $[-8,7]$ in prime list order. For odd $n$, the unused high nibble of an encoded private key must be zero.

Write $A(g)$ for the coefficient obtained by the action of vector $g$ on the base coefficient zero. Write $g\star X$ for its action on coefficient $X$. With least nonnegative residues, put

$$
F(z)=\min(z\bmod p,(-z)\bmod p),\qquad
C(u,v)=\left(F((u+v)/2), F((u-v)/2)\right).
$$

Halving means multiplying by $2^{-1}$ in $\mathbb F_p$. **Only after folding** do we use coordinate addition and subtraction modulo $B$. Each message is an ordered pair in $(\mathbb Z/B\mathbb Z)^2$, serialized as $[m_0 B+m_1]_{B^2}$. There is no carry between coordinates during masking.

## Hash inputs

The domain consists of ASCII `SG-DIFRA/R18/Chord/v1`, one zero byte and the profile label in two unsigned big-endian bytes. For each purpose concatenate the domain, one ASCII purpose byte, the encoded recipient public key and the serialized message. There are no separators or length fields.

* For `G`, read $W(16^n2^s)$ bytes of SHAKE256. Interpret the result as an unsigned big-endian integer and keep its low $4n+s$ bits. The high $4n$ bits of this retained block are the sender tape. The low $s$ bits give salt $r$. The three profiles discard 6, 7 and 6 high bits, respectively. The reduction is exact because $16^n2^s$ is a power of two.
* For `H`, read 32 bytes of SHAKE256. This is the shared key.

## Algorithms

**Key generation.** Sample a uniform tape $a$ and compute $U=F(A(a))$. Retry if $U=0$. Return $[U]_B$ as the public key and the original tape $[a]_{16^n}$ as the private key. Here and below a tape denotes its exponent vector when used in an action.

**Encapsulation.**

1. Read the canonical public integer $U$. Require $U\ne0$ and [valid curve membership](ARITHMETIC.md#which-curves-are-accepted). Invalid public keys raise `ValueError`.
2. Draw an integer uniformly below $B^2$ and split it by quotient and remainder modulo $B$ to obtain $m$. Compute the sender vector $b$ and salt $r$ using $G$.
3. Compute $V=F(A(b))$. Allow $V=0$. Compute the ordered mask $T=C(b\star U,-(b\star(-U)))$. The outer minus sign on the second output is essential.
4. Form $(d_0,d_1)=m+T$ coordinatewise modulo $B$. Return the ciphertext below and $H(m)$, in that order.

$$
\mathrm{ct}=\left[((rB+V)B+d_0)B+d_1\right]_{2^sB^3}.
$$

**Decapsulation.**

1. Use a generated private key. Read the ciphertext as one canonical integer below $2^sB^3$. Successive divisions by $B$ extract $d_1,d_0,V$ as remainders and leave $r$. The header is the integer quotient by $B^2$, which need not end on a byte boundary. Reject a malformed encoding or an invalid curve. The identity sender remains valid.
2. Reconstruct the public key from $a$. Compute $T=C(a\star V,a\star(-V))$. Subtract $T$ coordinatewise modulo $B$ from $(d_0,d_1)$ to recover $m$.
3. Run the entire deterministic encryption again using the recovered message, including both sender actions, the salt and the body. Compare every ciphertext byte. Return $H(m)$ only on equality. Ciphertext rejection returns `None`. Malformed local private keys are outside the game.

## Worked example

The small test uses $p=419$, $B=210$, primes $3,5,7$, label zero and an eight-bit salt. Label zero is unavailable through the public constructor. Take private bytes `0988`, giving vector $(1,0,0)$ and $U=158$. Take the message $(209,208)$, encoded as `ac42`. The three SHAKE256 bytes for $G$ are `d00510`. Dropping the unused high nibble leaves tape `005` and salt 16. Thus $b=(-8,-8,-3)$ and $A(b)=295$ folds to $V=124$.

The direct values $A(a+b)=40$ and $A(a-b)=199$ give midpoint $329$ and half-difference $130$ in the field. Folding gives $(90,130)$. Adding to the message modulo 210 gives $(89,128)$. The ciphertext integer is

$$
16\cdot210^3+124\cdot210^2+89\cdot210+128=153663218.
$$

Its bytes are `0928b6f2`. The recipient subtracts the same two coordinates to obtain $(209,208)$. The [worked regression](test_chord.py) also checks the 32-byte key.

## Origin and scope

The proposal is the specific folded two-coordinate prediction experiment, its additive use in a trapdoor injection and the exact Chord wire protocol. Its components have substantial prior art.

* [Castryck et al., CSIDH](https://joostrenes.nl/publications/csidh.pdf) provide the group action. [Chalcraft and Fryers, Kummer structures](https://arxiv.org/pdf/0806.0409#page=1) describe the unordered sum and difference on a sign quotient.
* [Sanso, Section 4, p. 5](https://opencryptology.org/2022/847/versions/20220627T134050Z.pdf#page=5) already combines the two oriented actions in a key derivation function. Chord changes coordinates on their field outputs before removing the two signs. [Yoneyama](https://doi.org/10.1587/transfun.2020CIP0011) already proposed compact CSIDH KEMs.
* The [explicit-rejection transformation](https://arxiv.org/abs/2203.10182) and its security bounds are inherited. A focused literature comparison has not established priority for this exact combination. The underlying linear algebra is elementary.

As in [Round 18](RELATED.md#family-classification), the family exclusion covers the lattice and code families behind the [standardized or selected NIST post-quantum KEMs](https://csrc.nist.gov/projects/post-quantum-cryptography). Chord uses a CSIDH-style isogeny action. Isogenies also appeared through SIKE in the [fourth round](https://csrc.nist.gov/pubs/ir/8545/final). A stricter exclusion of every family ever submitted would exclude Chord as well. SHAKE256 is a standard hash primitive.
