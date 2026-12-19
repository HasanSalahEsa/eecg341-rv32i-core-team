# Bonus - Assertions & Coverage

## 1. Overview

The optional bonus phase adds **Verilator-compatible pipeline invariant assertions** and **functional coverage** to the finished Phase 0-3 core, without changing how the processor behaves. Everything lives in one observation-only module (`rtl/core_assertions.sv`, all ports are inputs) that is instantiated at the bottom of `rtl/core_top.sv`.

| File | Purpose |
|---|---|
| `rtl/core_assertions.sv` | 18 pipeline-invariant assertions and 37 functional-coverage points. |
| `rtl/core_top.sv` | One instance of `core_assertions` added at the end of the module. |
| `Makefile` | `core_assertions.sv` added to `RTL_SRCS`; new `COV=on` option builds with Verilator `--coverage` (`--assert` was already enabled). |
| `sw/sim_main.cpp` | Small C++ `main()` used only for `COV=on` builds (Verilator 5.020's generated main does not write `coverage.dat`). |
| `sw/cov_regress.py` | Runs every test program, merges the coverage counters and Verilator's `coverage.dat`, writes `coverage_report.md`. |
| `sw/mutation_test.py` | Injects 7 deliberate RTL bugs into a scratch copy of the project and checks that an assertion catches each one. |
| `tb/programs/bonus_exc_during_mem_stall.s` | New directed test: an exception arrives while MEM is stalled on a cache miss. |

The testbench `tb/tb_core.sv` needed no change: the assertion module prints its own summary at the end of every simulation.

**Commands**

```bash
bash sw/regress.sh                  # full regression, assertions active in every config
python3 sw/cov_regress.py           # merged functional coverage -> coverage_report.md
python3 sw/mutation_test.py         # bug-injection proof that the assertions fire
python3 sw/mutation_test.py --keep M1   # keep the scratch copy (waveform for the demo)
```

## 2. Assertions (pipeline invariants)

Each check has the form "whenever *antecedent* holds, *consequent* must hold". A violation prints `Assertion failed ... <name>` and stops the simulation. The antecedent is also counted, so the report shows that every check was really exercised (an assertion that never triggers proves nothing).

| Check | Invariant |
|---|---|
| `chk_no_double_retire` | The same instruction never retires in two consecutive cycles. |
| `chk_no_retire_after_mem_stall` | Nothing retires in the cycle after a MEM-stall cycle (a bubble must enter MEM/WB). |
| `chk_mem_stall_needs_mem_op` | MEM only stalls when a load/store is in the MEM stage. |
| `chk_no_redirect_while_mem_stall` | EX never redirects the PC while the pipeline is frozen by a MEM stall. |
| `chk_fwd_sel_legal` | The forwarding select is never `2'b11`. |
| `chk_fwd_a_exmem_legal`, `chk_fwd_b_exmem_legal` | A value is forwarded from EX/MEM only if that slot is valid (not squashed), writes a register, is **not x0**, and matches the consumer's source register. |
| `chk_fwd_a_memwb_legal`, `chk_fwd_b_memwb_legal` | The same rule for forwarding from MEM/WB. |
| `chk_fwd_a_priority`, `chk_fwd_b_priority` | MEM/WB is chosen only if EX/MEM has no match (the newest value wins). |
| `chk_load_use_one_cycle` | A load-use stall lasts exactly one cycle. |
| `chk_stall_inserts_bubble` | A load-use stall leaves a bubble in ID/EX. |
| `chk_trap_redirects_to_vector` | An exception redirects to `TRAP_VECTOR` in the same cycle. |
| `chk_trap_fetches_handler_next_cycle` | The PC is `TRAP_VECTOR` one cycle later (bounded exception redirect). |
| `chk_trap_squashes_faulting_instr` | The faulting instruction never reaches MEM/WB (precise exception). |
| `chk_redirect_flushes_front` | After any EX redirect, IF/ID and ID/EX hold no instruction (no wrong-path instruction survives). |
| `chk_redirect_target_fetched` | The cycle after a redirect fetches from the redirect target. |

## 3. Regression with the assertions active

The unmodified design must still pass everything. `sw/regress.sh` runs every test program on 6 hardware configurations (cache on/off, direct-mapped and 2-way, static and dynamic branch prediction, several memory latencies). All **30 programs x 6 configurations = 180 runs** pass, and no assertion fires.

![Figure 1 - sw/regress.sh: 180/180 passed with the assertions enabled](images/fig1_regression_180of180.png)

*Figure 1 - Full regression with the assertions active: `regression: 180/180 passed`.*

## 4. Functional coverage

Each coverage point is a cycle counter plus a `cover property` (collected by Verilator `--coverage`). The points are grouped into hazards, branches, exceptions and the memory system. A single program only exercises part of them. For example, the exception test `p2_exc_all` alone exercises 15 of the 18 checks and 23 of the 37 points (Figures 2a and 2b), which is why the counters are merged over all test programs by `sw/cov_regress.py`.

![Figure 2a - one program with +COVREPORT (part 1)](images/fig2a_single_program_report_part1.png)

![Figure 2b - one program with +COVREPORT (part 2)](images/fig2b_single_program_report_part2.png)

*Figure 2a/2b - Report for a single program (`p2_exc_all`, `+COVREPORT`): `checks exercised 15/18, coverage points hit 23/37 (no assertion failed)`. `NEVER EXERCISED` / `-` only means this program does not touch that case.*

After merging all 30 programs (default configuration):

![Figure 3 - merged coverage summary](images/fig3_coverage_summary.png)

*Figure 3 - `python3 sw/cov_regress.py`: **37/37 coverage points hit, 18/18 invariant checks exercised**.*

One point was missing on the first merged run: `exc_deferred_by_mem_stall` (an exception arriving while MEM is stalled). The directed test `tb/programs/bonus_exc_during_mem_stall.s` was written for it. It also passes against `golden_model.py`, so the exception is taken precisely after the stall ends.

With `PRED=static`, `br_predicted_taken_ok` can never be hit (a static not-taken predictor never predicts taken), so that configuration reports 36/37 by design.

**Invariant checks (how many times each antecedent occurred, all programs)**

| Check | Times exercised |
|---|---:|
| `chk_no_double_retire` | 4193 |
| `chk_no_retire_after_mem_stall` | 4374 |
| `chk_mem_stall_needs_mem_op` | 4374 |
| `chk_no_redirect_while_mem_stall` | 4374 |
| `chk_fwd_sel_legal` | 11005 |
| `chk_fwd_a_exmem_legal` | 1510 |
| `chk_fwd_b_exmem_legal` | 425 |
| `chk_fwd_a_memwb_legal` | 183 |
| `chk_fwd_b_memwb_legal` | 750 |
| `chk_fwd_a_priority` | 183 |
| `chk_fwd_b_priority` | 750 |
| `chk_load_use_one_cycle` | 495 |
| `chk_stall_inserts_bubble` | 496 |
| `chk_trap_redirects_to_vector` | 19 |
| `chk_trap_fetches_handler_next_cycle` | 19 |
| `chk_trap_squashes_faulting_instr` | 19 |
| `chk_redirect_flushes_front` | 270 |
| `chk_redirect_target_fetched` | 270 |

**Hazards (forwarding / stalls)**

| Coverage point | Cycles | Status |
|---|---:|:---:|
| `hz_fwd_a_from_exmem` | 1510 | HIT |
| `hz_fwd_a_from_memwb` | 183 | HIT |
| `hz_fwd_b_from_exmem` | 425 | HIT |
| `hz_fwd_b_from_memwb` | 750 | HIT |
| `hz_double_hazard` | 306 | HIT |
| `hz_x0_dependency_ignored` | 31 | HIT |
| `hz_load_use_stall` | 495 | HIT |
| `hz_load_data_forwarded` | 596 | HIT |
| `hz_forward_into_branch` | 1039 | HIT |

**Branches and jumps**

| Coverage point | Cycles | Status |
|---|---:|:---:|
| `br_resolved` | 1126 | HIT |
| `br_taken` | 950 | HIT |
| `br_not_taken` | 176 | HIT |
| `br_mispredict` | 201 | HIT |
| `br_predicted_taken_ok` | 844 | HIT |
| `br_predicted_not_taken_ok` | 81 | HIT |
| `br_type_beq` | 145 | HIT |
| `br_type_bne` | 921 | HIT |
| `br_type_blt` | 25 | HIT |
| `br_type_bge` | 31 | HIT |
| `br_type_bltu` | 2 | HIT |
| `br_type_bgeu` | 2 | HIT |
| `br_jal` | 30 | HIT |
| `br_jalr` | 21 | HIT |

**Exceptions**

| Coverage point | Cycles | Status |
|---|---:|:---:|
| `exc_illegal_instr` | 5 | HIT |
| `exc_ecall` | 7 | HIT |
| `exc_load_misaligned` | 3 | HIT |
| `exc_store_misaligned` | 4 | HIT |
| `exc_deferred_by_mem_stall` | 55 | HIT |

**Memory system (cache / TLB / stalls)**

| Coverage point | Cycles | Status |
|---|---:|:---:|
| `mem_load` | 1170 | HIT |
| `mem_store` | 156 | HIT |
| `mem_subword_access` | 19 | HIT |
| `mem_stall_cycle` | 4374 | HIT |
| `cache_hit` | 1083 | HIT |
| `cache_miss` | 243 | HIT |
| `tlb_hit` | 1083 | HIT |
| `tlb_miss_walk_started` | 243 | HIT |
| `tlb_miss_serviced` | 243 | HIT |

The cache and TLB events were cross-checked against the design's own counters (hits = accesses - misses) on several programs, so the memory-system numbers match `p3_results.md`.

## 5. Proof that the assertions really fire (bug injection)

Passing assertions only mean something if they fail when the design is wrong. `sw/mutation_test.py` injects **one deliberate bug at a time** into a scratch copy of the project, builds it, runs a test program and checks that an assertion stops the simulation. The original files are never touched.

| ID | Bug injected | Program | Caught by |
|---|---|---|---|
| M1 | x0 protection removed from EX/MEM forwarding | `p1_x0_forwarding` | `chk_fwd_a_exmem_legal` |
| M2 | Forwarding priority swapped (older MEM/WB beats newer EX/MEM) | `p1_double_hazard` | `chk_fwd_a_priority` |
| M3 | Exception redirects to the wrong handler address | `p2_demo_trap` | `chk_trap_redirects_to_vector` |
| M4 | Faulting instruction not squashed | `p2_demo_trap` | `chk_trap_squashes_faulting_instr` |
| M5 | Wrong-path instruction not flushed from IF/ID on a redirect | `p2_branch_flush` | `chk_redirect_flushes_front` |
| M6 | Load-use stall inserts no bubble | `p1_load_use_alu` | `chk_no_double_retire` (fires first; `chk_stall_inserts_bubble` would follow) |
| M7 | MEM stall does not turn MEM/WB into a bubble | `p3_spatial` | `chk_no_retire_after_mem_stall` (fires first; `chk_no_double_retire` would follow) |

![Figure 4 - mutation test summary: 7/7 injected bugs caught](images/fig4_mutation_summary.png)

*Figure 4 - `python3 sw/mutation_test.py`: each injected bug is stopped by an assertion with a readable message. **7/7 injected bugs caught.***

### Waveform of a caught bug (M1: x0 forwarded)

In mutation M1 the `x0 != 0` condition was removed from the EX/MEM forwarding comparison. Running `p1_x0_forwarding` on that broken design gives the waveform below.

![Figure 5 - waveform of mutation M1](images/fig5_waveform_M1_x0_forwarding.png)

*Figure 5 - Mutation M1. At 35 ns `exmem_valid_q` goes high and `fwd_a_sel` becomes `01` (operand A forwarded from EX/MEM) although `exmem_rd_addr_q` and `idex_rs1_addr_q` are both `00`, i.e. the value of x0 is being forwarded. `chk_fwd_a_exmem_legal` detects this and the simulation stops right after this cycle, which is why the waveform ends at 40 ns.*

## 6. AI usage (Bonus)

*Edit this section so it describes what your team actually did.*

- **AI tool:** Claude (Anthropic).
- **Prompts:** the project README files, the instructor's project outline and the team's repository were given to the tool, with the request for a step-by-step plan and the code for the optional Assertions & Coverage phase.
- **What was generated:** `rtl/core_assertions.sv`, the instantiation in `rtl/core_top.sv`, the Makefile changes, `sw/cov_regress.py`, `sw/mutation_test.py`, `sw/sim_main.cpp`, the directed test `bonus_exc_during_mem_stall.s`, and a draft of this section.
- **How the output was verified, corrected or rejected:**
  - The generated code was built and run with Verilator 5.020, and the full 6-configuration regression was re-run (180/180 passed, Figure 1).
  - The first build failed lint with a `SYNCASYNCNET` warning (the reset signal was used both synchronously and asynchronously). The module was changed to use the same asynchronous reset as the rest of the design, and the warning was suppressed only around the `cover property` lines, which merely observe the reset.
  - Verilator 5.020's generated `main()` never writes `coverage.dat`, so `coverage.dat` was missing. A small custom `sim_main.cpp` is used for `COV=on` builds.
  - The first definition of the `cache_hit` coverage point reported 8 hits where the design's own statistics gave 7. It was corrected and cross-checked against the `STATS` line on five programs (hits = accesses - misses).
  - The first merged run missed `exc_deferred_by_mem_stall`, which led to the new directed test.
  - The assertions were validated by bug injection (7/7 caught, Figures 4 and 5), and the unmodified design was shown to pass with no assertion failing.
