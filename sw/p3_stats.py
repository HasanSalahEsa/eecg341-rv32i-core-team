#!/usr/bin/env python3
"""
p3_stats.py - Phase 3 measurements for the report.

Builds the core in four memory configurations, runs every p3_*.s locality
test in each, and prints cache hit rate, TLB hit rate, cycles and CPI as
Markdown tables you can paste into docs/report_template.md (section 3.2).

Run from the project root:   python3 sw/p3_stats.py
Optional:                    python3 sw/p3_stats.py --mem-lat 7
"""
import argparse, glob, os, re, subprocess, sys

def sh(cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, text=True, **kw).stdout

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mem-lat", type=int, default=3)
    ap.add_argument("--max-cycles", type=int, default=100000)
    args = ap.parse_args()
    L = str(args.mem_lat)

    configs = [  # (label, make variables)
        ("ideal mem",   ["CACHE=off", "MEM_LAT=0"]),
        ("no cache",    ["CACHE=off", f"MEM_LAT={L}"]),
        ("DM cache",    ["CACHE=on",  f"MEM_LAT={L}", "ASSOC=1"]),
        ("2-way cache", ["CACHE=on",  f"MEM_LAT={L}", "ASSOC=2"]),
    ]
    progs = sorted(glob.glob("tb/programs/p3_*.s"))
    if not progs:
        sys.exit("no tb/programs/p3_*.s found - run from the project root")
    for p in progs:
        sh([sys.executable, "sw/asm.py", p, "-o", p[:-2] + ".hex"])

    res = {}  # (prog, label) -> dict
    for label, mk in configs:
        sh(["make", "build"] + mk)
        sim = sh(["make", "-s", "print-bin"] + mk).strip()
        for p in progs:
            out = sh([sim, f"+PROGRAM={p[:-2]}.hex", f"+MAX_CYCLES={args.max_cycles}"])
            m = re.search(r"STATS (.*)", out)
            if not m:
                sys.exit(f"no STATS line for {p} [{label}] (raise --max-cycles?)")
            res[(p, label)] = {k: int(v) for k, v in re.findall(r"(\w+)=(\d+)", m.group(1))}

    def pct(n, d): return f"{100.0 * n / d:5.1f}" if d else "  n/a"
    name = lambda p: os.path.basename(p)[:-2]

    print(f"\n### Hit rates (MEM_LAT={L}, 16 sets x 16 B lines, 8-entry TLB, 256 B pages)\n")
    print("| Test | Cache hit % (DM) | Cache hit % (2-way) | TLB hit % |")
    print("| :--- | :---: | :---: | :---: |")
    for p in progs:
        dm, tw = res[(p, "DM cache")], res[(p, "2-way cache")]
        print(f"| {name(p)} | {pct(dm['cache_acc']-dm['cache_miss'], dm['cache_acc'])} "
              f"| {pct(tw['cache_acc']-tw['cache_miss'], tw['cache_acc'])} "
              f"| {pct(dm['tlb_acc']-dm['tlb_miss'], dm['tlb_acc'])} |")

    print("\n### Cycles / CPI\n")
    hdr = " | ".join(f"{l} cycles | {l} CPI" for l, _ in configs)
    print(f"| Test | retired | {hdr} |")
    print("| :--- | :---: |" + " :---: | :---: |" * len(configs))
    for p in progs:
        r = res[(p, configs[0][0])]["retired"]
        cells = []
        for l, _ in configs:
            c = res[(p, l)]["cycles"]
            cells += [str(c), f"{c / r:.2f}"]
        print(f"| {name(p)} | {r} | " + " | ".join(cells) + " |")
    print()

if __name__ == "__main__":
    main()
