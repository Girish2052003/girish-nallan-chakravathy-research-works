"""Cross-check the EasyCrypt replay record. This check does not invoke a solver."""
from hashlib import sha256
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
DEPENDENCIES = ("Chord.ec", "TwoStage.ec", "Failure.ec")
BASE = (
    "Advantage.ec", "Bound.ec", "Bridge.ec", "Callback.ec", "Combined.ec",
    "Condition.ec", "Cursor.ec", "Decision.ec", "Delay.ec", "DigitLaw.ec",
    "Early.ec", "Entropy.ec", "Factor.ec", "Fair.ec", "Joint.ec",
    "KeyPool.ec", "LazyKey.ec", "Linked.ec", "MessageLaw.ec", "MessagePool.ec",
    "Observe.ec", "Pool.ec", "PooledSource.ec", "Prefix.ec", "Radix.ec",
    "Readback.ec", "Retry.ec", "Source.ec", "Tape.ec", "TapeLaw.ec",
    "TapedPools.ec",
)
FORBIDDEN = re.compile(r"\b(?:admit|axiom|abort|pragma|sorry|admitted)\b", re.I)


def require(ok, message):
    if not ok:
        raise SystemExit(f"game-lift: {message}")


def main():
    subprocess.run([sys.executable, "-IB", str(HERE / "extract.py")], check=True)
    files = sorted(HERE.glob("*.ec"))
    require(tuple(path.name for path in files) == BASE, "unexpected local source set")
    inputs = [HERE / ".." / "easycrypt" / name for name in DEPENDENCIES] + files
    expected = ["EasyCrypt lazy oracle, conditioning and fixed pools with Z3 4.12.6"]
    count = 0
    for path in inputs:
        data = path.read_bytes()
        require(not FORBIDDEN.search(data.decode()), f"review proof directives in {path.name}")
        expected.append(f"{sha256(data).hexdigest()}  {path.relative_to(HERE)}")
    for path in sorted(inputs, key=lambda source: source.name):
        if path.name in DEPENDENCIES:
            expected.append(f"replayed dependency {path.name}")
            continue
        text = path.read_text()
        lemmas = re.findall(r"^lemma (\S+)", text, re.M)
        require(lemmas and len(set(lemmas)) == len(lemmas), f"check declaration names in {path.name}")
        require(len(lemmas) == len(re.findall(r"\bqed\.", text)), f"check proof endings in {path.name}")
        expected.extend(f"verified {path.name} {name}" for name in lemmas)
        count += len(lemmas)
    expected += [
        "Inverted cache insertion rejected in separate negative control.",
        "Changed key completion gate rejected in separate negative control.",
        "Proof replay completed.",
    ]
    require((HERE / "CHECKS.txt").read_bytes() == ("\n".join(expected) + "\n").encode(),
            "run check.sh and review changed results")
    print(f"{count} additional EasyCrypt lemma records in {len(files)} files, "
          "three replayed dependencies and two rejected mutations")


if __name__ == "__main__":
    main()
