"""Reconcile the published C proof ledger with the checked local inventories."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
BMC = ROOT/"c90/verification/bmc/results"


def require(value, label):
    if not value:
        raise ValueError(f"Ledger mismatch for {label}")


def original():
    # bmc/audit.py already checked the complete list against targets.txt.
    rows = (BMC/"summary.txt").read_text().splitlines()[2:]
    total = 0
    for row in rows:
        mode, driver, _, status = row.split()
        report = (BMC/f"{mode}-{driver}.txt").read_text()
        n = re.findall(r"^\*\* 0 of (\d+) failed ",report,re.M)
        require(len(n)==1 and status=="PASS",row)
        total += int(n[0])
    return len(rows),total


def verify(report, bounded, text=None):
    """Report comes from deep_audit. 'bounded' is the record_audit tally."""
    def value(pattern):
        hits = re.findall(pattern, report, re.M)
        require(len(hits)==1, pattern)
        return int(hits[0])

    def cbmc(tag, prefix=""):
        hits = re.findall(prefix+r"(\d+) CBMC "+tag+r", (\d+) property instances",report,re.M)
        require(len(hits)==1, tag)
        return tuple(map(int,hits[0]))

    def combined(*pairs):
        return tuple(map(sum,zip(*pairs)))

    def spans(name):
        hits = re.findall(r"^(\d+) CBMC analyses, (\d+) property instances in "+name+r"$",report,re.M)
        require(len(hits)==1,name)
        return tuple(map(int,hits[0]))

    counts = [
        (value(r"^(\d+) WP goals across "), *combined(cbmc("initialization handoffs"),
          cbmc("struct assignment checks"),cbmc("value comparisons"))),
        (sum(value(f"^{name} records match inputs, "+r"(\d+) ") for name in
             ("Sampler","Receiver","Routing","Keygen")), *cbmc("cases")),
        (value(r"^Checked stored inventory only\. all goals (\d+) "),
         *combined(spans("tape"),cbmc("analyses","^Connected callbacks, "))),
        (value(r"^Record inspection only \{'WP': (\d+),"),
         len(re.findall(r"^\S+ \d+ CBMC properties$",report,re.M)),
         sum(map(int,re.findall(r"^\S+ (\d+) CBMC properties$",report,re.M)))),
        (value(r"^(\d+) WP goal instances, "), value(r"^\d+ WP goal instances, (\d+) CBMC runs"),
         value(r"^\d+ WP goal instances, \d+ CBMC runs with (\d+) properties")),
        (value(r"^Stored inventory only\. (\d+) goals including"),0,0),
        (0,*spans("byte-loops")),
        (0,*original()),
        (0,*bounded),
    ]
    total=combined(*counts)
    if text is None:
        text=(ROOT/"VERIFICATION.md").read_text()
    table=text.split("## Accounting for the C proof records\n")[1].split("\n## ")[0]
    rows=[line.rsplit("|",4)[1:4] for line in table.splitlines() if line.startswith("| ")][2:]
    require(len(rows)==len(counts)+1,"table size")
    for row,expected in zip(rows,counts+[total]):
        got=tuple(x.strip(" *") for x in row)
        require(got==tuple(f"{n:,}" for n in expected),row)
    print(f"C ledger agrees with the records, {total[0]} WP obligations, "
          f"{total[1]} CBMC runs and {total[2]} CBMC properties")
