
### Hit rates (MEM_LAT=3, 16 sets x 16 B lines, 8-entry TLB, 256 B pages)

| Test | Cache hit % (DM) | Cache hit % (2-way) | TLB hit % |
| :--- | :---: | :---: | :---: |
| p3_conflict |   0.0 |  95.1 |  97.1 |
| p3_spatial |  74.5 |  74.5 |  98.8 |
| p3_subword |  81.8 |  86.4 |  90.9 |
| p3_temporal |  98.5 |  98.5 |  99.5 |
| p3_tlb_hit |  95.6 |  95.6 |  98.0 |
| p3_tlb_thrash |  90.0 |  90.0 |   0.0 |

### Cycles / CPI

| Test | retired | ideal mem cycles | ideal mem CPI | no cache cycles | no cache CPI | DM cache cycles | DM cache CPI | 2-way cache cycles | 2-way cache CPI |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| p3_conflict | 310 | 317 | 1.02 | 626 | 2.02 | 2044 | 6.59 | 378 | 1.22 |
| p3_spatial | 791 | 940 | 1.19 | 1423 | 1.80 | 1187 | 1.50 | 1187 | 1.50 |
| p3_subword | 28 | 31 | 1.11 | 97 | 3.46 | 106 | 3.79 | 89 | 3.18 |
| p3_temporal | 1013 | 1120 | 1.11 | 2335 | 2.31 | 1164 | 1.15 | 1164 | 1.15 |
| p3_tlb_hit | 516 | 523 | 1.01 | 1138 | 2.21 | 630 | 1.22 | 630 | 1.22 |
| p3_tlb_thrash | 1127 | 1380 | 1.22 | 2013 | 1.79 | 2849 | 2.53 | 2849 | 2.53 |

