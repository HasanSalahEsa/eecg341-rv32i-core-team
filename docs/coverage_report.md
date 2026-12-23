# Bonus - functional coverage and assertion activity

30 test programs, config: default

**Coverage points hit: 37/37**   **Invariant checks exercised: 18/18**

## Invariant checks (antecedent hit counts)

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

## Hazards (forwarding / stalls)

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

## Branches and jumps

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

## Exceptions

| Coverage point | Cycles | Status |
|---|---:|:---:|
| `exc_illegal_instr` | 5 | HIT |
| `exc_ecall` | 7 | HIT |
| `exc_load_misaligned` | 3 | HIT |
| `exc_store_misaligned` | 4 | HIT |
| `exc_deferred_by_mem_stall` | 55 | HIT |

## Memory system (cache / TLB / stalls)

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
