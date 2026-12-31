"""Account for every C source and header in the publication.

The inventory detects unassigned files and drift in the reviewed inputs.
Only running the listed commands checks their stated properties.
"""
from pathlib import Path
import hashlib
import re
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[1]
C = ROOT/"c90"


def reject_unless(ok, detail):
    if not ok:
        raise ValueError(f"C source coverage mismatch: {detail}")


def coverage():
    groups = [
        ("Library", "provider big-endian deductive shake-init validation-init codec-init source-flow sampler-wp byte-loops fast vectors extended memcheck lean mathlib objects tools calls composition arithmetic radix",
         "chord.h internal.h shake.h chord.c action.c field.c point.c shake.c"),
        ("Wrapper", "provider big-endian deductive source-flow byte-loops packages vectors extended memcheck objects calls tools", "checked/checked.h checked/checked.c"),
        ("Tape", "provider big-endian packages tape tape-init deductive source-flow objects game-lift", "tape/tape.c tape/tape.h"),
        ("Tape tests", "tape tape-split", "tape/test.c tape/model.c tape/split.c"),
        ("Tape amalgamation", "packages tape tape-split", "single/chord_tape.c"),
        ("Demo", "fast packages", "demo.c"),
        ("Amalgamation", "packages extended", "single/chord_bounded.c single/chord_checked.c"),
        ("Fixtures", "fast vectors extended", "tests/kat.c tests/vectors.h tests/velu.h tests/check_actions.c "
         "tests/check_affine.c tests/check_tiny_field.c tests/codec.c"),
        ("Wrapper tests", "packages tools vectors extended", "checked/test.c"),
        ("Wrapper model", "calls", "checked/model.c"),
    ]
    models = [
        ("big-endian","big-endian","driver.c"),
        ("action-links", "calls", "calls.c"),
        ("provider", "provider", "monitor.c"),
        ("sampler-wp", "sampler-wp", "bits.c"),
        ("shake-init", "shake-init", "objects.c point-call.c"),
        ("arithmetic", "lean", "export.c"),
        ("bmc", "tools", "cases.c"),
        ("composition", "composition", "api.c children.h group.c prefix.c"),
        ("ct", "tools", "trace.c"),
        ("ct", "memcheck", "full.c"),
        ("decision", "calls", "gate.c"),
        ("dispatch", "calls", "interface.c"),
        ("eva", "tools", "entry.c"),
        ("framing", "calls", "frame.c"),
        ("guards", "calls", "guard.c"),
        ("keccak", "calls", "round.c sponge.c"),
        ("limbs", "arithmetic", "arithmetic.c bound.c columns.c init.c iterate.c scalar.c"),
        ("limbs", "lean", "schedule.c"),
        ("radix", "radix", "cuts.c eva.c fixtures.c row.c"),
        ("ranges", "objects", "snapshot.c"),
        ("zmod", "arithmetic", "pad.c"),
    ]
    for folder, commands, names in models:
        groups.append(("Analysis", commands,
                       " ".join("verification/"+folder+"/"+n for n in names.split())))
    return groups


def assignments():
    index = {}
    for kind, commands, names in coverage():
        for name in names.split():
            reject_unless(name not in index and commands.strip(), name)
            index[name] = (kind, commands)
    return index


def check(directory=C, manifest=ROOT/"SHA256SUMS"):
    mapping = assignments()
    actual = {f.relative_to(directory).as_posix() for f in directory.rglob("*")
              if f.suffix.lower() in (".c", ".h") and (f.is_file() or f.is_symlink())}
    reject_unless(actual == set(mapping), sorted(actual ^ set(mapping)))
    rows = re.findall(r"^([0-9a-f]{64})  c90/(.+\.[ch])$", manifest.read_text(), re.M)
    listed = {n:s for s,n in rows}
    reject_unless(len(listed) == len(rows) and set(listed) == actual, "publication manifest")
    for name in actual:
        file = directory/name
        reject_unless(not file.is_symlink() and file.is_file(), name)
        reject_unless(hashlib.sha256(file.read_bytes()).hexdigest() == listed[name], name)
    for folder, kind in (("trace", "Library"), ("checked-trace", "Wrapper")):
        sums = directory/"verification"/folder/"Reviewed.sha256"
        reviewed = {n:s for s,n in re.findall(r"^([0-9a-f]{64})  (\S+)$", sums.read_text(), re.M)}
        expected = {name for name,(role,_) in mapping.items() if role == kind}
        if kind == "Wrapper":
            expected.add("chord.h")
        reject_unless(reviewed == {k:listed[k] for k in expected}, sums)
    return len(actual)


def controls():
    """Corrupt only disposable copies. Expect rejection for each change."""
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        local = base/"c90"
        manifest = base/"SHA256SUMS"
        for name in [*assignments(), "verification/trace/Reviewed.sha256",
                     "verification/checked-trace/Reviewed.sha256"]:
            (local/name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(C/name, local/name)
        shutil.copyfile(ROOT/"SHA256SUMS", manifest)
        check(local, manifest)

        def rejected(reason):
            try:
                check(local, manifest)
            except ValueError as exc:
                reject_unless(reason in str(exc), exc)
                return
            raise ValueError(f"Undetected negative control: {reason}")

        extra = local/"new.c"
        extra.write_text("/* missing replay assignment */")
        rejected("new.c")
        extra.unlink()
        source = local/"checked/checked.c"
        old = hashlib.sha256(source.read_bytes()).hexdigest()
        source.write_bytes(source.read_bytes()+b"\n")
        rejected("checked/checked.c")
        new = hashlib.sha256(source.read_bytes()).hexdigest()
        manifest.write_text(manifest.read_text().replace(old,new))
        rejected("checked-trace/Reviewed.sha256")
        source.unlink()
        rejected("checked/checked.c")


if __name__ == "__main__":
    check()
    controls()
    for name,(kind, commands) in sorted(assignments().items()):
        print(f"{name}\t{kind}\t{commands}")
