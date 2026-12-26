"""Run fresh Chord exchanges or replay deliberately public examples."""
import argparse
from hashlib import shake_256
import json
from pathlib import Path
from time import perf_counter

from chord_kem import ChordKEM, PROFILES


def example(kem):
    raw = shake_256(b"public-test-only/" + kem.domain).digest(
        kem.sk_bytes + kem.message_bytes)
    tape = int.from_bytes(raw[:kem.sk_bytes], "big") % kem.tapes
    sk = tape.to_bytes(kem.sk_bytes, "big")
    pk = kem._public(kem._vector(tape))
    m = int.from_bytes(raw[kem.sk_bytes:], "big") % kem.messages
    ct, key = kem._encaps_with_message(pk, m)
    return dict(label=kem.label, sk=sk.hex(), pk=pk.hex(),
                m=m.to_bytes(kem.message_bytes, "big").hex(), ct=ct.hex(), key=key.hex())


def run(kem, replay):
    start = perf_counter()
    if replay:
        path = Path(__file__).with_name(f"chord_{kem.label}.json")
        record = example(kem)
        if record != json.loads(path.read_bytes()):
            raise RuntimeError("public example mismatch")
        pk, sk, ct, key = (bytes.fromhex(record[k]) for k in ("pk", "sk", "ct", "key"))
    else:
        pk, sk = kem.keygen()
        ct, key = kem.encaps(pk)
    if kem.decaps(sk, ct) != key:
        raise RuntimeError("key mismatch")
    sizes = tuple(map(len, (pk, sk, ct, key)))
    if sizes != (kem.pk_bytes, kem.sk_bytes, kem.ct_bytes, 32):
        raise RuntimeError("size mismatch")
    mode = "fresh"
    if replay:
        # Preserve V and both body coordinates. The same recovered message
        # forces the original salt, so this must reject even for constant G.
        salt, tail = divmod(int.from_bytes(ct, "big"), kem.B**3)
        changed = ((salt ^ 1)*kem.B**3 + tail).to_bytes(kem.ct_bytes, "big")
        if kem.decaps(sk, changed) is not None:
            raise RuntimeError("expected rejection of different salt")
        mode = "public replay and salt rejection"
    print(kem.label, mode, "OK, bytes", *sizes, f"seconds {perf_counter()-start:.3f}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label", type=int, nargs="?", choices=PROFILES)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--vectors", action="store_true", help="replay published examples")
    modes.add_argument("--sizes", action="store_true", help="only print byte counts")
    args = parser.parse_args()
    for label in ([args.label] if args.label else PROFILES):
        kem = ChordKEM(label)
        if args.sizes:
            print(label, kem.pk_bytes, kem.sk_bytes, kem.ct_bytes, 32)
        else:
            run(kem, args.vectors)
