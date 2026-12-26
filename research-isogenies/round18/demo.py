"""Run a fresh reference exchange or replay public, deterministic fixtures."""
import argparse
import json
from hashlib import shake_256
from pathlib import Path
from time import perf_counter

from cycle_kem import CycleKEM, PROFILES


def require(result, description):
    if not result:
        raise RuntimeError(description)


def exchange(kem, fixture=False):
    started = perf_counter()
    if fixture:
        raw = shake_256(b"public-test-only/" + kem.domain).digest(kem.sk_bytes + kem.field.width)
        sk = raw[:kem.sk_bytes]
        pk = kem._public(sk)
        m = int.from_bytes(raw[kem.sk_bytes:], "big") % kem.p
    else:
        pk, sk = kem.keygen()
    generated = perf_counter()
    if fixture:
        ct, key = kem._encaps_with_message(pk, m)
    else:
        ct, key = kem.encaps(pk)
    encapsulated = perf_counter()
    require(kem.decaps(sk, ct) == key, "shared keys differ")
    decapsulated = perf_counter()
    require((len(pk), len(sk), len(ct), len(key)) ==
            (kem.pk_bytes, kem.sk_bytes, kem.ct_bytes, 32), "encoding mismatch")
    # Change the body to another canonical field element. A rejection here
    # exercises the FO check rather than a length or range failure.
    w = kem.field.width
    changed = (int.from_bytes(ct[-w:], "big") + 1) % kem.p
    require(kem.decaps(sk, ct[:-w] + changed.to_bytes(w, "big")) is None, "accepted mutation")
    print(f"{kem.label}: bytes {len(pk)} {len(sk)} {len(ct)} {len(key)} | "
          f"agreement OK, changed body rejected | seconds "
          f"{generated-started:.3f} {encapsulated-generated:.3f} "
          f"{decapsulated-encapsulated:.3f} {perf_counter()-decapsulated:.3f}", flush=True)
    if fixture:
        return dict(label=kem.label, sk=sk.hex(), pk=pk.hex(), m=hex(m),
                    ct=ct.hex(), key=key.hex())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=int, nargs="?", choices=PROFILES)
    parser.add_argument("--vectors", action="store_true", help="replay public test vectors")
    parser.add_argument("--sizes", action="store_true", help="only compute sizes")
    args = parser.parse_args()
    for label in ([args.profile] if args.profile else PROFILES):
        kem = CycleKEM(label)
        if args.sizes:
            print(label, kem.p.bit_length(), kem.pk_bytes, kem.sk_bytes, kem.ct_bytes, 32)
        elif args.vectors:
            path = Path(__file__).with_name(f"vector_{label}.json")
            require(exchange(kem, True) == json.loads(path.read_text()), "vector mismatch")
        else:
            exchange(kem)
