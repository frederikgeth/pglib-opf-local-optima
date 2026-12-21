# pglib-opf-local-optima

Second AC-OPF solutions in eight unmodified PGLib-OPF v23.07 cases, with solution files you can check yourself.

Each of the first six instances has a point **A** at PGLib's reported objective (to the five digits PGLib prints) and a second
point **B** that costs more. On the two 30,000-bus instances, B sits in a cluster of nearby points with slightly
different objectives, published as **C** and **D**.

Points added on 20 Dec 2026:
- a third level **C** on case1888_rte;
- **Aprime** on case1888_rte__sad, 4.94 $/h below A (Francois Pacaud's A′);
- two more instances:
  - case13659_pegase__api, with A, a point **Aprime** 119.39 $/h below it, and **A1** 30.41 $/h above it. Aprime reads
    9.3857e+06 at PGLib's five digits, against the reported 9.3858e+06. The three points differ in two small voltage
    pockets (buses 12137-12140, and buses 12131, 12132, 5090 and their neighbours), each at the top or the bottom of its
    voltage band. **A2**, added in review, is the fourth combination, with both pockets high: 9,385,980.63, which is
    Aprime plus both pocket costs (119.39 + 149.79). A2 was found from A by fixing the voltages of buses 12131, 12132 and
    5090 at 1.1, solving, releasing and polishing; it has the `.json.gz` and `.m.gz` files only.
  - case20758_epigrids__api, with A and B;
- further cluster points: **E** on case30000_goc, and **E** and **F** on case30000_goc__sad.
  case30000_goc__sad E is better read as a shoulder of B's basin than as a separate local optimum. On a cost profile
  from E to B (re-optimising with the projection of the generator outputs onto the direction from E to B fixed at
  successive steps), the cost rises only 0.0043 $/h (3e-9 relative) above E before falling to B. That is below
  the objective effect of Ipopt's default bound relaxation (4e-9 to 2e-7 relative, see below), and tellegen's POUNCE solver,
  warm-started from E, returns B's objective. E stays in the repository because it passes all four checks.

Every point is feasible and stationary (a KKT point) for PowerModels.jl's `ACPPowerModel` OPF on the unmodified
library file, to Ipopt's tolerance and with no bound relaxation (`bound_relax_factor` 0). The second-order necessary condition for a local minimum holds to rounding
at 25 of the 27 points and is inconclusive at two; see [What the checks establish](#what-the-checks-establish).
No point is an isolated minimum: each lies on a set of equal-cost solutions.

| Instance | Buses | A ($/h) | B ($/h) | Gap | Further points |
|---|---:|---:|---:|---:|---|
| case179_goc__sad | 179 | 762,532.54 | 788,698.54 | +3.43 % | |
| case1888_rte | 1,888 | 1,402,530.92 | 1,462,613.85 | +4.28 % | C 1,462,907.59 |
| case1888_rte__sad | 1,888 | 1,413,923.05 | 1,462,835.95 | +3.46 % | Aprime 1,413,918.11 (below A) |
| case13659_pegase__api | 13,659 | 9,385,830.84 | | | Aprime 9,385,711.45 (below A); A1 9,385,861.25; A2 9,385,980.63 |
| case20758_epigrids | 20,758 | 2,618,635.69 | 2,640,136.04 | +0.82 % |  |
| case20758_epigrids__api | 20,758 | 3,126,508.30 | 3,160,903.72 | +1.10 % | |
| case30000_goc | 30,000 | 1,142,331.61 | 1,487,045.21 | +30.18 % | C 1,487,021.01; D 1,487,014.16; E 1,487,054.31 |
| case30000_goc__sad | 30,000 | 1,309,979.07 | 1,317,260.93 | +0.56 % | C 1,317,280.38; D 1,317,269.46; E 1,317,261.81 (shoulder of B); F 1,317,273.81 |

## Check a point

You need Julia 1.12. From the repository root:

```bash
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. verify.jl case1888_rte          # checks 1-3 for all points of an instance
julia --project=. second_order.jl case1888_rte B  # check 4 for one point
```

On the first run, `verify.jl` downloads the PGLib-OPF file from
[power-grid-lib/pglib-opf](https://github.com/power-grid-lib/pglib-opf) at tag v23.07 into `data/`. It stops if
the file's SHA-256 differs from `data/SHA256SUMS`. To use a local copy of the library instead, set `PGLIB_DIR`
to its root.

The checks:

1. **Data.** The network in the point file equals the one PowerModels builds from the PGLib file, in every field
   except the solution (bus `vm`, `va`; generator `pg`, `qg`). The `.json.gz` and `.m.gz` files hold the same point.
2. **Feasibility.** PowerModels' AC OPF is built on the PGLib file and every constraint is evaluated at the point.
   The objective there and the largest violation are printed.
3. **Restart.** Ipopt is warm-started from the point twice: with polish options (`tol` 1e-9, `mu_init` 1e-6,
   `bound_push` and `bound_frac` 1e-8) and with default options, both with `bound_relax_factor` 0. Ipopt "stays" if it returns the same objective
   to 1e-7 relative, which is below the smallest gap between two published points of an instance (6.7e-7, between B and E of
   case30000_goc__sad).
   Staying under polish options shows the point is stationary. It does not show the point is a minimum,
   because Ipopt started at a saddle point with a small barrier parameter would stay too. The default-options
   restart is reported for information and does not affect pass or fail. Its outcome can depend on the machine
   as well as the options: on case13659_pegase__api, with Ipopt's default bound relaxation, A went to Aprime and A1
   to A in the contributor's run, while on a second machine A stayed and A1 went to Aprime.
4. **Second order** (`second_order.jl`). The script polishes the point in PowerModels' model, then checks
   stationarity and LICQ on the active set, and computes the spectrum of the reduced Hessian of the Lagrangian.
   It repeats this with the model's exact symmetries removed, and with every constraint of slack up to 1e-5,
   1e-4 and 1e-3 treated as active, then prints a verdict on the second-order necessary and sufficient
   conditions.

`run_all.sh` runs all four checks on every point and writes the outputs to `results/`, which holds our own run.
Everything is computed in floating point; nothing is interval-certified, and no point is proven globally optimal.

The two 30,000-bus instances need several minutes per solve, and `second_order.jl` needs several GB of
memory on them. Continuous integration re-runs `verify.jl` on the instances up to 1,888 buses; it does not
run `second_order.jl`.

## What the checks establish

All 27 points pass checks 1-3: the data match, the largest constraint violation is at most 8.9e-10, and the point
is stationary under the polish restart. Check 4 and the default restart differ by point (from `results/`):

| Instance | Point | LICQ | Second-order necessary condition | Near-zero eigenvalues left after removing exact symmetries | Default restart |
|---|---|---|---|---:|---|
| case179_goc__sad | A | holds | holds | 1 | stays |
| case179_goc__sad | B | holds | holds | 1 | stays |
| case1888_rte | A | holds | holds | 30 | stays |
| case1888_rte | B | holds | holds | 27 | stays |
| case1888_rte | C | holds | holds | 27 | moves to A |
| case1888_rte__sad | A | holds | holds | 30 | stays |
| case1888_rte__sad | B | holds | holds | 27 | stays |
| case1888_rte__sad | Aprime | holds | holds | 30 | moves to A |
| case13659_pegase__api | A | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | Aprime | fails | holds | 169 | moves to A |
| case13659_pegase__api | A1 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A2 | fails | holds | 169 | moves to A |
| case20758_epigrids | A | holds | holds | 2 | stays |
| case20758_epigrids | B | holds | holds | 2 | stays |
| case20758_epigrids__api | A | fails | holds | 2 | stays |
| case20758_epigrids__api | B | fails | holds | 0 | stays |
| case30000_goc | A | fails | **inconclusive** | 38 | stays |
| case30000_goc | B | holds | holds | 16 | stays |
| case30000_goc | C | holds | holds | 16 | moves to D |
| case30000_goc | D | holds | holds | 16 | stays |
| case30000_goc | E | holds | holds | 16 | moves to D |
| case30000_goc__sad | A | fails | **inconclusive** | 23 | stays |
| case30000_goc__sad | B | holds | holds | 0 | moves to C |
| case30000_goc__sad | C | fails | holds | 0 | moves to B |
| case30000_goc__sad | D | fails | holds | 0 | stays |
| case30000_goc__sad | E | holds | holds | 0 | moves elsewhere |
| case30000_goc__sad | F | fails | holds | 0 | moves elsewhere |

Where the last-but-one column is 0 and LICQ holds (case30000_goc__sad B and E), the second-order sufficient condition
holds up to the symmetries: the point is a strict local minimum once equal-cost swaps between generators on the
same bus are factored out. Everywhere else the sufficient condition is not established.

- **No bound relaxation.** By default Ipopt relaxes every bound by 1e-8 relative (`bound_relax_factor`). The
  scripts set that factor to 0, and the points were written by `polish.jl` with it at 0, so every variable is
  within its bounds as the instance states them. What check 2 still reports (at most 8.9e-10) is the residual
  of a power-balance equation at every point. With the default factor Ipopt returns objectives 4e-9 to 2e-7 lower, by using the relaxed bounds.
  The points added on 20 Dec 2026 were found with the default factor and re-solved by `polish.jl` like the others;
  their `pglib_opf_<instance>_<X>.m.gz` files still hold the point as found, 7e-9 to 2.1e-7 cheaper in relative terms.
- **Two points are certified to a looser tolerance.** From A of case30000_goc__sad, Ipopt with `tol` 1e-9 and no
  bound relaxation ends `ALMOST_LOCALLY_SOLVED` (its acceptable tolerance) at the same point on every restart;
  with `tol` 1e-8 it ends `LOCALLY_SOLVED` at an objective 3e-10 higher. A of case20758_epigrids__api also ends
  `ALMOST_LOCALLY_SOLVED` under `polish.jl` and the polish restart. Both files hold the `tol` 1e-9 result, with that
  status recorded, and `second_order.jl` measures stationarity residuals of 4.0e-6 and 2.4e-6 there against
  1.3e-7 or less at the other 25 points (the cost gradient is of order 6e3 to 1.3e4). The other 25 points end
  `LOCALLY_SOLVED`.
- **Not strict minima.** The reduced Hessian has eigenvalues that are zero to rounding at every point. Some are
  exact symmetries (reactive power, or equal-cost active power, moved between generators on one bus); outside
  case30000_goc__sad B to F and case20758_epigrids__api B others remain after those are removed. On case179_goc__sad the
  objective is unchanged, to all printed digits, when the reactive output of generator 2 is fixed up to 0.2 pu
  away from its value at A or B and the rest re-optimised. Each file is therefore one representative of a set of
  equal-cost solutions, and another solver run can return different generator outputs at the same objective.
  case30000_goc has 2,244 zero-cost generators out of 3,526, and a default Ipopt restart from its point B moves
  outputs by up to 6.2 MW while the objective changes by 6e-8 relative.
- **Why LICQ fails on the added instances.** On both it fails for a structural reason, not because of the point.
  - case20758_epigrids__api: three pairs of identical parallel branches (7354/7355, 17181/17182, 17176/17177) are
    at their thermal limits, so the two limit rows of each pair are identical.
  - case13659_pegase__api: bus 7509 is a dead-end bus carrying only a shunt (`bs` 0.0019), and its voltage sits at
    the 1.1 upper bound; the LICQ test fails on that bus's rows.
- **Inconclusive at A of the two 30,000-bus instances.** LICQ fails there, and the reduced Hessian on the
  strongly active set has negative eigenvalues (-0.198 for case30000_goc__sad, -1.9e-3 for case30000_goc). They
  disappear once constraints with slack up to 1e-5 (respectively 1e-3) are treated as active. Ipopt's barrier
  solution cannot tell whether the tens of constraints in that band are active, so the test cannot decide. Fixing the
  reactive output of the generator that dominates the worst direction (3339, respectively 3338) at several
  values and re-optimising never lowered the objective.
- **Cluster points need polish options.** B to F of the 30,000-bus instances differ by 7e-7 to 2.7e-5
  relative in objective. Each is stationary under the polish restart. Under default options Ipopt leaves C and E of
  case30000_goc for D's objective, and in case30000_goc__sad goes from B to C's objective and from C to B's, and
  from E and F to 1,317,277.71 and 1,317,279.32, which are none of the published points.
  Which of these moves happen depends on the solver options: with Ipopt's default bound relaxation the pattern
  was different.
  - On case13659_pegase__api, A and A1 go to Aprime's objective, and Aprime and A2 to A's.
- **How the points were found is not part of this repository.** The scripts verify the points; they do not
  regenerate them from a documented starting point. `polish.jl` only re-solves from a point already in the
  file, which is how the current files were written. Each point added on 20 Dec 2026 is a partial exception: the
  header of its `pglib_opf_<instance>_<X>.m.gz` file states the run that found it, namely the formulation, the
  per-unit base, the form of the thermal limit, the starting point and the Ipopt options.

## Files

| Path | Contents |
|---|---|
| `points/<instance>/<X>.json.gz` | PowerModels result for point X: solution (bus `vm`, `va` and the power-balance duals `lam_kcl_r`, `lam_kcl_i`; generator `pg`, `qg`; branch flows `pf`, `qf`, `pt`, `qt`), objective, solver status, versions |
| `points/<instance>/<X>.m.gz` | The same point as a MATPOWER case written by PowerModels, with the solution in the bus and gen tables (MW, MVAr, degrees), for non-Julia users |
| `points/<instance>/pglib_opf_<instance>_<X>.m.gz` | Points added on 20 Dec 2026 only: the PGLib file, line for line, with the point written in: bus VM, VA; gen PG, QG, and VG = the solved VM of the generator's bus; branch flows PF, QF, PT, QT as columns 14-17; the objective as `mpc.f`. A header states how the point was found and what the checks found. After `gunzip` it runs as is in MATLAB/MATPOWER (the function name matches the file name) |
| `data/SHA256SUMS` | SHA-256 of the eight PGLib-OPF v23.07 files |
| `verify.jl` | Checks 1-3 |
| `second_order.jl` | Check 4 |
| `polish.jl` | Rewrites a point file from an Ipopt re-solve started at the point it holds (polish options, no bound relaxation) |
| `src/common.jl` | Shared code: PGLib download and hash check, point reading, data comparison |
| `results/<instance>/` | Output of `run_all.sh` on our machine; `verify_<X>.txt` is `verify.jl` run on one added point |
| `Project.toml`, `Manifest.toml` | Pinned Julia 1.12, PowerModels 0.21.7, JuMP 1.32.1, Ipopt.jl 1.17.0 (Ipopt 3.14.20) |

Conventions in the `.json.gz` files: per-unit on the case's `baseMVA`, angles in radians. The `.m.gz` files
follow MATPOWER (MW, MVAr, degrees). They are PowerModels' export of the parsed case, so they lack PGLib's
header comments and numbers can differ from the PGLib file in the last digit (check 1 reports the largest
difference, at most 9.1e-13). PowerModels' `parse_file` moves the reference bus of both case1888_rte variants
from bus 1320 to bus 1675, and the `.m.gz` files carry bus 1675 as reference. Tools that keep bus 1320 as
reference must rotate all angles by a constant before comparing.

The `pglib_opf_*.m.gz` files keep PGLib's bus types, so bus 1320 stays the reference of the case1888_rte variants.
They carry the same angles as the other files, with VA = 0 at bus 1675. MATPOWER fixes the reference angle at the value
in the file, so they need no rotation. Their PF, QF are at the file's `fbus`, as in MATPOWER. PowerModels reverses 25
parallel branches of case13659_pegase__api when it parses the file, and keeps `pf`, `qf` as read. For those branches
the parsed values are therefore at PowerModels' `t_bus`.

## Contributing

Found another local optimum of one of these instances, or of any other unmodified PGLib-OPF case? Or a point
cheaper than A? Open a pull request that adds `points/<instance>/<X>.json.gz` and `.m.gz` in the same format,
and the output of `verify.jl` and `second_order.jl` for it.

## Citation

TBD (arXiv note and Zenodo DOI).

## Licence

The solution points (`points/`) and check outputs (`results/`) are released under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (see `points/LICENSE`); the scripts under the
BSD 3-clause licence (see `LICENSE`). The network data inside the `.m.gz` files is PGLib-OPF's, under its own licence.
