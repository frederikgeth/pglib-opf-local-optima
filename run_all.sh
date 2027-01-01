#!/usr/bin/env bash
# Re-run checks 1-4 on every published point and write the outputs to results/<instance>/.
#   ./run_all.sh                     all instances
#   ./run_all.sh case1888_rte ...    selected instances
# The two 30,000-bus instances take the longest (second_order.jl needs several GB of memory there).
# Exit status 1 if any script fails.
set -uo pipefail
cd "$(dirname "$0")"
export OPENBLAS_NUM_THREADS=${OPENBLAS_NUM_THREADS:-4}
insts=("$@")
[ ${#insts[@]} -eq 0 ] && insts=(case179_goc__sad case1888_rte case1888_rte__sad case8387_pegase case8387_pegase__api case8387_pegase__sad case9241_pegase case9241_pegase__sad case13659_pegase case13659_pegase__api case13659_pegase__sad case20758_epigrids case20758_epigrids__api case30000_goc case30000_goc__sad)
clean() { grep -v -e '^ *$' -e '^downloading '; }   # blank lines, and the one-off download notice
status=0
for inst in "${insts[@]}"; do
  mkdir -p "results/$inst"
  julia --project=. verify.jl "$inst" 2>&1 | clean > "results/$inst/verify.txt" || { status=1; echo "$inst: verify.jl FAILED"; }
  grep summary "results/$inst/verify.txt"
  for f in points/"$inst"/*.json.gz; do
    X=$(basename "$f" .json.gz)
    out="results/$inst/second_order_$X.txt"
    { julia --project=. -e 'using PowerModels, JuMP, Ipopt; println("PowerModels $(pkgversion(PowerModels)), JuMP $(pkgversion(JuMP)), Ipopt.jl $(pkgversion(Ipopt)), Julia $VERSION")'
      julia --project=. second_order.jl "$inst" "$X"; } 2>&1 | clean > "$out" || { status=1; echo "$inst $X: second_order.jl FAILED"; }
    echo "$inst $X:"; grep -A3 'verdict' "$out" | tail -3
  done
done
exit $status
