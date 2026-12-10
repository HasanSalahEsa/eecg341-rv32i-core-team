#!/usr/bin/env bash
# Run every .s in tb/programs against the golden model for several hardware configs.
# Usage: bash sw/regress.sh            (from the project root)
set -u
CONFIGS=(
  "CACHE=on  ASSOC=1 MEM_LAT=3"
  "CACHE=on  ASSOC=2 MEM_LAT=3"
  "CACHE=on  ASSOC=1 MEM_LAT=0"
  "CACHE=on  ASSOC=1 MEM_LAT=7 PRED=static"
  "CACHE=off MEM_LAT=3"
  "CACHE=off MEM_LAT=0"
)
fail=0; total=0
for cfg in "${CONFIGS[@]}"; do
  echo "=== config: $cfg"
  make build $cfg >/dev/null 2>build.log || { echo "BUILD FAILED"; tail -20 build.log; exit 1; }
  for prog in tb/programs/*.s; do
    total=$((total+1))
    if make test $cfg PROGRAM=$prog MAX_CYCLES=50000 >run.log 2>&1 && grep -q "^PASS" run.log; then
      :
    else
      fail=$((fail+1)); echo "  FAIL: $prog"
    fi
  done
done
rm -f build.log run.log
echo "regression: $((total-fail))/$total passed"
[ $fail -eq 0 ]
