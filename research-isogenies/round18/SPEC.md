# Round 18 reference specification v1

The two public entries in each pair remain in their original order. This order fixes the polynomial coefficients. The public profile label $t$ is agreed outside the byte strings. All integers use fixed-width unsigned big-endian encoding, including leading zero bytes.

## Profiles

Take the odd primes from 3 through the indicated endpoint, inclusive, in increasing order and then append the stated last prime. Write $n$ for the list length and $p=4\prod_i\ell_i-1$. [Certificate checks](ARITHMETIC.md) establish the three field primes. We chose the field sizes so each $4t$-bit challenge embeds without reduction. These are engineering choices for a research experiment.

| $t$ | Endpoint | Append | $n$ | Bits of $p$ | Field bytes $w$ | Pair bytes $b$ | Challenge bytes $h$ |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 128 | 379 | 701 | 75 | 520 | 65 | 130 | 64 |
| 192 | 569 | 607 | 104 | 777 | 98 | 194 | 96 |
| 256 | 739 | 911 | 131 | 1030 | 129 | 258 | 128 |

* The field width is $w=\lceil\operatorname{bitlen}(p)/8\rceil$. Reject a field encoding at or above $p$.
* Put $B=(p+1)/2$ and $b=\lceil\operatorname{bitlen}(B^2-1)/8\rceil$. Pack an ordered pair $(x,y)$ with $0\le x,y<B$ as $Bx+y$ in $b$ bytes. Reject numbers at or above $B^2$. Quotient and remainder by $B$ give the pair. Validate both curve coefficients before acting on externally supplied entries.
* A tape has $n$ bytes. Byte $z_i$ gives exponents $\lfloor z_i/16\rfloor-8$ and $(z_i\bmod 16)-8$ for the first and second vectors respectively. The byte order follows the prime list. Exponent zero is encoded by nibble 8. Positive exponents select the rational kernel.
* The header consists of $b$ bytes for a pair and $h=t/2$ bytes for $r$. The ciphertext is the header followed by one field element of width $w$. No flags, cached public key, padding fields or additional tag are assumed. The private key occupies $n$ bytes. The public key occupies $b$ bytes.

## Functions

Use $A$, $L$, $U$, $V$, $P$ and $T$ as defined in the [mathematical experiment](PROBLEM.md). The action on a coefficient and an exponent vector is implemented by `Field.act`. A call to `_pair` applies both vectors to the base coefficient zero and takes their sign classes.

For each hash, concatenate the following fields in order.

| Field | Bytes |
|---|---|
| Domain | ASCII `SG-DIFRA/R18/Cycle/v1` followed by a single zero byte |
| Profile | $t$ in two bytes |
| Purpose | One ASCII byte, `G` or `H` |
| Public key | Its canonical $b$ bytes |
| Message | $m$ in $w$ bytes |

Apply SHAKE256 to this concatenation. For $G$ read $n+h$ bytes. For $H$ read 32 bytes. Both purposes use the same encoding rules. No other hash inputs enter the protocol.

## Key generation

1. Sample $n$ uniform random bytes and split them into two vectors $a_0,a_1$.
2. Compute $U=(L(a_0),L(a_1))$. Repeat from step 1 if either entry is zero or the two entries agree.
3. Return the packed $U$ as `pk` and the original $n$ bytes as `sk`. The private key is sufficient to recreate the public key.

## Encapsulation

1. Validate the public key length, pair range, curve membership, distinctness and nonzero entries. Reject an invalid public key.
2. Sample $m$ uniformly in $\mathbb F_p$. Interpret the first $n$ bytes of $G(m)$ as two sender vectors $b_0,b_1$. Interpret its remaining $h$ bytes as the challenge $r$.
3. Compute $V=(L(b_0),L(b_1))$. Keep all values, including zero and repeats. For each $(i,j)$, apply $b_j$ to the two coefficients $U_i$ and $-U_i$ modulo $p$. Square each result in the field. Use the resulting four ordered cells to compute $T=P(r)$.
4. Output `ct` consisting of the packed $V$, the $h$ challenge bytes and the field encoding of $D=m+T\bmod p$. Output `key` as $H(m)$.

## Decapsulation

1. For a generated `sk`, any ciphertext with wrong type or length, noncanonical field or pair, or invalid curve gives the explicit rejection result `None`. The sender pair may contain equal or zero entries. A malformed local key is an API error outside the security game.
2. Derive `pk` by applying the private vectors to the base. For cell $(i,j)$ apply $a_i$ to the two coefficients $V_j$ and $-V_j$ modulo $p$. Square each result. Compute $T=P(r)$ in the same row-major order. Set $m=D-T\bmod p$.
3. Recompute the header from $G(m)$ and form the expected ciphertext using this header and the encoding of $m+T\bmod p$. Compare all ciphertext bytes. On mismatch return `None`. On a match return $H(m)$.

**Why the abbreviated re-encryption is exact.** The expected body using the already calculated $T$ is the received canonical body. If the headers differ, full re-encryption also rejects. If the headers agree, they specify the same pair $V$ and point $r$. The lift identity makes $T$ a function only of $U,V,r$, even if the new sender tape differs from another tape giving that header. Thus full re-encryption would produce that same body. The decision agrees with explicit-rejection Fujisaki–Okamoto on every ciphertext. Byte comparison uses `compare_digest`, but the rest of the implementation is variable-time.

## Test fixtures

Each `vector_*.json` contains public example data only. Derive its bytes by SHAKE256 on ASCII `public-test-only/` followed by the domain including the zero byte and two-byte profile. Read $n+w$ bytes. The first $n$ give the example private tape and the final $w$ give an integer reduced modulo $p$ for the example message. The reduction only fixes a reproducible fixture. The fresh API uses `secrets.randbelow(p)` for exact uniform sampling. The integer `m` is shown in hexadecimal, and all byte strings are lower-case hex preserving leading zeros. Never use these tapes as real keys.

## Decoded transcript for interoperability tests

[wire_digests.json](wire_digests.json) gives the lowercase hexadecimal SHA-256 digest of one decoded transcript per public example. This test includes the example's private exponents and shared key. Use only the published fixtures. The transcript never enters the KEM or its wire format.

Concatenate the following parts in order without separators. Use fixed-width unsigned big-endian integers except for the signed exponent bytes.

1. Encode $t$ in two bytes.
2. Encode $p,U_0,U_1,V_0,V_1$ in $w$ bytes each. Unpack each pair first and keep its entry order.
3. Append the complete vectors $a_0,a_1,b_0,b_1$ in that order. Each occupies $n$ bytes in prime list order. Split the example private tape and the first $n$ bytes of $G(m)$ as specified above. Write each resulting exponent as a single signed byte in two's complement.
4. Append the $h$ challenge bytes, then $D$ and $m$ in $w$ bytes each, then the 32 bytes of the example shared key.

The input to SHA-256 has $2+7w+4n+h+32$ bytes. This check is independent of JSON whitespace and line endings.
