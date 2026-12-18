#!/usr/bin/env bash
# Re-run checks 1-4 on every published point and write the outputs to results/<instance>/.
#   ./run_all.sh                     all instances
#   ./run_all.sh case1888_rte ...    selected instances
# The two 30,000-bus instances take the longest (second_order.jl needs several GB of memory there).
set -u
cd "$(dirname "$0")"
export OPENBLAS_NUM_THREADS=${OPENBLAS_NUM_THREADS:-4}
insts=("$@")
[ ${#insts[@]} -eq 0 ] && insts=(case179_goc__sad case1888_rte case1888_rte__sad case20758_epigrids case30000_goc case30000_goc__sad)
for inst in "${insts[@]}"; do
  mkdir -p "results/$inst"
  julia --project=. verify.jl "$inst" 2>&1 | grep -v -e '^\*\*\*' -e 'Ipopt' -e 'For more information' -e '^ *$' > "results/$inst/verify.txt"
  grep summary "results/$inst/verify.txt"
  for f in points/$inst/*.json.gz; do
    X=$(basename "$f" .json.gz)
    julia --project=. second_order.jl "$inst" "$X" 2>&1 | grep -v -e '^\*\*\*' -e 'Ipopt' -e 'For more information' > "results/$inst/second_order_$X.txt"
    echo "$inst $X: $(grep -m1 'LICQ' "results/$inst/second_order_$X.txt" | sed 's/^ *//')"
  done
done
