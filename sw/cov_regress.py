#!/usr/bin/env python3
"""Bonus: merge functional coverage over every test program.

Usage (from the project root):
    python3 sw/cov_regress.py                  # default hardware config
    python3 sw/cov_regress.py CACHE=on ASSOC=2 # extra make variables

What it does
  1. builds the core with Verilator --coverage   (make build COV=on ...)
  2. runs every tb/programs/*.s with +COVDUMP, which makes
     rtl/core_assertions.sv print one "COVPT <name> <cycles>" line per
     coverage point and one "CHKPT <name> <times>" line per invariant check
  3. sums the counters over all programs and prints / saves a table
     (coverage_report.md - paste it into the report)
  4. merges the per-run coverage.dat files (Verilator's own cover-property
     and line coverage) into coverage.dat and annotates the RTL into
     cov_annotate/ if the verilator_coverage tool is available.

If any simulation prints an assertion failure the script reports it and
exits non-zero.
"""
import glob
import os
import re
import shutil
import subprocess
import sys

MAKE_VARS = [a for a in sys.argv[1:] if "=" in a]
MAX_CYCLES = 50000

GROUPS = [
    ("Hazards (forwarding / stalls)", "hz_"),
    ("Branches and jumps", "br_"),
    ("Exceptions", "exc_"),
    ("Memory system (cache / TLB / stalls)", ("mem_", "cache_", "tlb_")),
]


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def main():
    os.makedirs("cov_runs", exist_ok=True)
    for f in glob.glob("cov_runs/*.dat"):
        os.remove(f)

    print("== building with --coverage ...")
    build = run(["make", "build", "COV=on"] + MAKE_VARS)
    if build.returncode != 0:
        print(build.stdout[-2000:], build.stderr[-2000:])
        sys.exit("BUILD FAILED")
    sim = run(["make", "print-bin", "COV=on"] + MAKE_VARS).stdout.strip().splitlines()[-1]

    programs = sorted(glob.glob("tb/programs/*.s"))
    cov, chk, failed = {}, {}, []
    for prog in programs:
        name = os.path.splitext(os.path.basename(prog))[0]
        hexf = prog[:-2] + ".hex"
        run([sys.executable, "sw/asm.py", prog, "-o", hexf])
        # Verilator writes coverage.dat into the current directory, so every
        # program runs in its own scratch folder and the file is renamed.
        wd = os.path.join("cov_runs", name)
        os.makedirs(wd, exist_ok=True)
        r = run([os.path.abspath(sim), f"+PROGRAM={os.path.abspath(hexf)}",
                 f"+MAX_CYCLES={MAX_CYCLES}", "+COVDUMP"], cwd=wd)
        if os.path.exists(os.path.join(wd, "coverage.dat")):
            shutil.move(os.path.join(wd, "coverage.dat"), f"cov_runs/{name}.dat")
        shutil.rmtree(wd, ignore_errors=True)
        out = r.stdout + r.stderr
        if r.returncode != 0 or "Assertion failed" in out or "%Error" in out:
            failed.append(name)
            print(f"  ASSERTION/SIM FAILURE in {name}:")
            print("    " + "\n    ".join(out.strip().splitlines()[-6:]))
            continue
        for line in out.splitlines():
            m = re.match(r"(COVPT|CHKPT) (\S+) (\d+)$", line)
            if m:
                d = cov if m.group(1) == "COVPT" else chk
                d[m.group(2)] = d.get(m.group(2), 0) + int(m.group(3))
        print(f"  ran {name}")

    if not cov:
        sys.exit("no coverage data collected")

    lines = []
    hit = sum(1 for v in cov.values() if v)
    chk_hit = sum(1 for v in chk.values() if v)
    lines.append(f"# Bonus - functional coverage and assertion activity\n")
    lines.append(f"{len(programs) - len(failed)} test programs, "
                 f"config: {' '.join(MAKE_VARS) or 'default'}\n")
    lines.append(f"**Coverage points hit: {hit}/{len(cov)}**   "
                 f"**Invariant checks exercised: {chk_hit}/{len(chk)}**\n")

    lines.append("## Invariant checks (antecedent hit counts)\n")
    lines.append("| Check | Times exercised |\n|---|---:|")
    for k, v in chk.items():
        lines.append(f"| `{k}` | {v}{'' if v else '  **NOT EXERCISED**'} |")

    for title, pre in GROUPS:
        lines.append(f"\n## {title}\n")
        lines.append("| Coverage point | Cycles | Status |\n|---|---:|:---:|")
        for k, v in cov.items():
            if k.startswith(pre):
                lines.append(f"| `{k}` | {v} | {'HIT' if v else 'MISS'} |")
    text = "\n".join(lines) + "\n"
    open("coverage_report.md", "w").write(text)
    print("\n" + text)

    # Verilator's own coverage database (cover properties + line coverage)
    dats = sorted(glob.glob("cov_runs/*.dat"))
    tool = shutil.which("verilator_coverage")
    if dats and tool:
        run([tool, "--write", "coverage.dat"] + dats)
        shutil.rmtree("cov_annotate", ignore_errors=True)
        a = run([tool, "--annotate", "cov_annotate", "--annotate-min", "1", "coverage.dat"])
        print("Verilator coverage merged into coverage.dat; annotated RTL in cov_annotate/")
        if a.returncode != 0:
            print(a.stderr[-500:])
    print("Saved coverage_report.md")
    if failed:
        print("FAILED programs:", ", ".join(failed))
        sys.exit(1)


if __name__ == "__main__":
    main()
