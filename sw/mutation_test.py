#!/usr/bin/env python3
"""Bonus: prove that the assertions in rtl/core_assertions.sv really fire.

For each mutation below the script
  1. copies the project into a scratch folder (your files are never touched),
  2. injects ONE deliberate bug into the RTL copy,
  3. builds it and runs a test program,
  4. checks that the expected assertion fired (simulation stops with
     "Assertion failed ... <check name>").

Usage (from the project root):
    python3 sw/mutation_test.py            # run every mutation
    python3 sw/mutation_test.py M3 M5      # run only some of them
    python3 sw/mutation_test.py --keep M1  # keep the scratch folder (open its
                                           # dump.vcd in GTKWave for the demo)
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

# id, description, file, old text, new text, program, expected check name
MUTATIONS = [
    ("M1", "x0 is forwarded from EX/MEM (x0 protection removed)",
     "rtl/hazard_unit.sv",
     "exmem_hit_a = exmem_reg_write && (exmem_rd_addr != 5'd0) &&",
     "exmem_hit_a = exmem_reg_write &&",
     "p1_x0_forwarding", "chk_fwd_a_exmem_legal"),
    ("M2", "forwarding priority swapped: older MEM/WB beats newer EX/MEM (operand A)",
     "rtl/hazard_unit.sv",
     "    if      (exmem_hit_a) fwd_a_sel = 2'b01;\n    else if (memwb_hit_a) fwd_a_sel = 2'b10;",
     "    if      (memwb_hit_a) fwd_a_sel = 2'b10;\n    else if (exmem_hit_a) fwd_a_sel = 2'b01;",
     "p1_double_hazard", "chk_fwd_a_priority"),
    ("M3", "exception redirects to the wrong handler address",
     "rtl/core_top.sv",
     "trap_ex          ? TRAP_VECTOR :",
     "trap_ex          ? 32'h0000_0008 :",
     "p2_demo_trap", "chk_trap_redirects_to_vector"),
    ("M4", "faulting instruction is not squashed (it keeps flowing to MEM/WB)",
     "rtl/core_top.sv",
     "end else if (trap_ex) begin\n      // Precise exception",
     "end else if (1'b0) begin\n      // Precise exception",
     "p2_demo_trap", "chk_trap_squashes_faulting_instr"),
    ("M5", "wrong-path instruction is not flushed from IF/ID on a redirect",
     "rtl/core_top.sv",
     "end else if (redirect_ex) begin\n      ifid_valid_q <= 1'b0;",
     "end else if (1'b0) begin\n      ifid_valid_q <= 1'b0;",
     "p2_branch_flush", "chk_redirect_flushes_front"),
    ("M6", "load-use stall does not insert a bubble into ID/EX",
     "rtl/hazard_unit.sv",
     "bubble_ex = load_use;",
     "bubble_ex = 1'b0;",
     "p1_load_use_alu", "chk_no_double_retire"),   # fires one cycle before chk_stall_inserts_bubble
    ("M7", "MEM stall does not turn MEM/WB into a bubble (instruction retires twice)",
     "rtl/core_top.sv",
     "end else if (mem_stall) begin\n      // Phase 3: the access in MEM is not done yet",
     "end else if (1'b0) begin\n      // Phase 3: the access in MEM is not done yet",
     "p3_spatial", "chk_no_retire_after_mem_stall"),   # fires one cycle before chk_no_double_retire
]

SKIP = shutil.ignore_patterns("obj_*", "cov_*", "coverage*", "*.vcd", "__pycache__",
                              "retire_log.txt", "golden_log.txt", ".git")


def sh(cmd, cwd):
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)


def main():
    args = sys.argv[1:]
    keep = "--keep" in args
    wanted = [a for a in args if a != "--keep"]
    todo = [m for m in MUTATIONS if not wanted or m[0] in wanted]
    results = []
    for mid, desc, path, old, new, prog, expect in todo:
        scratch = tempfile.mkdtemp(prefix=f"mut_{mid}_")
        work = os.path.join(scratch, "proj")
        shutil.copytree(".", work, ignore=SKIP)
        fpath = os.path.join(work, path)
        src = open(fpath).read()
        if src.count(old) != 1:
            print(f"{mid}: SKIPPED - the text to mutate was not found exactly once in {path}"
                  " (the RTL changed since this script was written)")
            results.append((mid, "SKIPPED"))
            continue
        open(fpath, "w").write(src.replace(old, new))

        print(f"\n[{mid}] {desc}\n     program: {prog}   expected check: {expect}")
        b = sh(["make", "build"], work)
        if b.returncode != 0:
            print("     BUILD FAILED:\n" + b.stdout[-800:] + b.stderr[-800:])
            results.append((mid, "BUILD FAILED"))
            continue
        binp = sh(["make", "print-bin"], work).stdout.strip().splitlines()[-1]
        sh([sys.executable, "sw/asm.py", f"tb/programs/{prog}.s", "-o", f"tb/programs/{prog}.hex"], work)
        r = sh([binp, f"+PROGRAM=tb/programs/{prog}.hex", "+MAX_CYCLES=50000"], work)
        out = r.stdout + r.stderr
        m = re.search(r"Assertion failed in [\w.\[\]]*?(\w+): (.*)", out)
        fired = m.group(1) if m else None
        if fired == expect:
            status = "CAUGHT"
        elif fired:
            status = f"CAUGHT (by {fired})"
        else:
            status = "NOT CAUGHT"
        print(f"     -> {status}")
        if m:
            print(f"        {m.group(0).strip()[:160]}")
        results.append((mid, status))
        if keep:
            print(f"     scratch copy kept: {work}  (waveform: {work}/dump.vcd)")
        else:
            shutil.rmtree(scratch, ignore_errors=True)

    print("\n==== mutation summary ====")
    for mid, st in results:
        print(f"  {mid}: {st}")
    caught = sum(1 for _, s in results if s.startswith("CAUGHT"))
    print(f"  {caught}/{len(results)} injected bugs caught by an assertion")
    sys.exit(0 if caught == len(results) else 1)


if __name__ == "__main__":
    main()
