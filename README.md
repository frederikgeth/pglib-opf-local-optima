# pglib-opf-local-optima

Second AC-OPF solutions in six unmodified PGLib-OPF v23.07 cases, with solution files you can check yourself.

Each instance has a point **A** at PGLib's reported objective (to the five digits PGLib prints) and a second
point **B** that costs more. On the two 30,000-bus instances, B sits in a cluster of nearby points with slightly
different objectives, published as **C** and **D**.

Every point is feasible and stationary (a KKT point) for PowerModels.jl's `ACPPowerModel` OPF on the unmodified
library file, to Ipopt's tolerance and with no bound relaxation (`bound_relax_factor` 0). The second-order necessary condition for a local minimum holds to rounding
at 14 of the 16 points and is inconclusive at two; see [What the checks establish](#what-the-checks-establish).
No point is an isolated minimum: each lies on a set of equal-cost solutions.

| Instance | Buses | A ($/h) | B ($/h) | Gap | Further points |
|---|---:|---:|---:|---:|---|
| case179_goc__sad | 179 | 762,532.54 | 788,698.54 | +3.43 % | |
| case1888_rte | 1,888 | 1,402,530.92 | 1,462,613.85 | +4.28 % | |
| case1888_rte__sad | 1,888 | 1,413,923.05 | 1,462,835.95 | +3.46 % | |
| case20758_epigrids | 20,758 | 2,618,635.69 | 2,640,136.04 | +0.82 % |  |
| case30000_goc | 30,000 | 1,142,331.61 | 1,487,045.21 | +30.18 % | C 1,487,021.01; D 1,487,014.16 |
| case30000_goc__sad | 30,000 | 1,309,979.07 | 1,317,260.93 | +0.56 % | C 1,317,280.38; D 1,317,269.46 |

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
   to 1e-7 relative, which is below the smallest gap between two published points of an instance (4.6e-6).
   Staying under polish options shows the point is stationary. It does not show the point is a minimum,
   because Ipopt started at a saddle point with a small barrier parameter would stay too. The default-options
   restart is reported for information and does not affect pass or fail.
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

All 16 points pass checks 1-3: the data match, the largest constraint violation is at most 8.9e-10, and the point
is stationary under the polish restart. Check 4 and the default restart differ by point (from `results/`):

| Instance | Point | LICQ | Second-order necessary condition | Near-zero eigenvalues left after removing exact symmetries | Default restart |
|---|---|---|---|---:|---|
| case179_goc__sad | A | holds | holds | 1 | stays |
| case179_goc__sad | B | holds | holds | 1 | stays |
| case1888_rte | A | holds | holds | 30 | stays |
| case1888_rte | B | holds | holds | 27 | stays |
| case1888_rte__sad | A | holds | holds | 30 | stays |
| case1888_rte__sad | B | holds | holds | 27 | stays |
| case20758_epigrids | A | holds | holds | 2 | stays |
| case20758_epigrids | B | holds | holds | 2 | stays |
| case30000_goc | A | fails | **inconclusive** | 38 | stays |
| case30000_goc | B | holds | holds | 16 | stays |
| case30000_goc | C | holds | holds | 16 | moves to D |
| case30000_goc | D | holds | holds | 16 | stays |
| case30000_goc__sad | A | fails | **inconclusive** | 23 | stays |
| case30000_goc__sad | B | holds | holds | 0 | moves to C |
| case30000_goc__sad | C | fails | holds | 0 | moves to B |
| case30000_goc__sad | D | fails | holds | 0 | stays |

Where the last-but-one column is 0 and LICQ holds (case30000_goc__sad B), the second-order sufficient condition
holds up to the symmetries: the point is a strict local minimum once equal-cost swaps between generators on the
same bus are factored out. Everywhere else the sufficient condition is not established.

- **No bound relaxation.** By default Ipopt relaxes every bound by 1e-8 relative (`bound_relax_factor`). The
  scripts set that factor to 0, and the points were written by `polish.jl` with it at 0, so every variable is
  within its bounds as the instance states them. What check 2 still reports (at most 8.9e-10) is the residual
  of a power-balance equation at every point. With the default factor Ipopt returns objectives 4e-9 to 2e-7 lower, by using the relaxed bounds.
- **One point is certified to a looser tolerance.** From A of case30000_goc__sad, Ipopt with `tol` 1e-9 and no
  bound relaxation ends `ALMOST_LOCALLY_SOLVED` (its acceptable tolerance) at the same point on every restart;
  with `tol` 1e-8 it ends `LOCALLY_SOLVED` at an objective 3e-10 higher. The file holds the `tol` 1e-9 result,
  with that status recorded, and `second_order.jl` measures a stationarity residual of 4.0e-6 there against
  1.3e-7 or less at the other 15 points (the cost gradient is of order 8e3). The other 15 points end
  `LOCALLY_SOLVED`.
- **Not strict minima.** The reduced Hessian has eigenvalues that are zero to rounding at every point. Some are
  exact symmetries (reactive power, or equal-cost active power, moved between generators on one bus); outside
  case30000_goc__sad B, C and D others remain after those are removed. On case179_goc__sad the
  objective is unchanged, to all printed digits, when the reactive output of generator 2 is fixed up to 0.2 pu
  away from its value at A or B and the rest re-optimised. Each file is therefore one representative of a set of
  equal-cost solutions, and another solver run can return different generator outputs at the same objective.
  case30000_goc has 2,244 zero-cost generators out of 3,526, and a default Ipopt restart from its point B moves
  outputs by up to 6.2 MW while the objective changes by 6e-8 relative.
- **Inconclusive at A of the two 30,000-bus instances.** LICQ fails there, and the reduced Hessian on the
  strongly active set has negative eigenvalues (-0.198 for case30000_goc__sad, -1.9e-3 for case30000_goc). They
  disappear once constraints with slack up to 1e-5 (respectively 1e-3) are treated as active. Ipopt's barrier
  solution cannot tell whether the tens of constraints in that band are active, so the test cannot decide. Fixing the
  reactive output of the generator that dominates the worst direction (3339, respectively 3338) at several
  values and re-optimising never lowered the objective.
- **Cluster points need polish options.** B, C and D of the 30,000-bus instances differ by 5e-6 to 2e-5
  relative in objective. Each is stationary under the polish restart. Under default options Ipopt leaves C of
  case30000_goc for D's objective, and in case30000_goc__sad goes from B to C's objective and from C to B's.
  Which of these moves happen depends on the solver options: with Ipopt's default bound relaxation the pattern
  was different.
- **How the points were found is not part of this repository.** The scripts verify the points; they do not
  regenerate them from a documented starting point. `polish.jl` only re-solves from a point already in the
  file, which is how the current files were written.

## Files

| Path | Contents |
|---|---|
| `points/<instance>/<X>.json.gz` | PowerModels result for point X: solution (bus `vm`, `va` and the power-balance duals `lam_kcl_r`, `lam_kcl_i`; generator `pg`, `qg`; branch flows `pf`, `qf`, `pt`, `qt`), objective, solver status, versions |
| `points/<instance>/<X>.m.gz` | The same point as a MATPOWER case written by PowerModels, with the solution in the bus and gen tables (MW, MVAr, degrees), for non-Julia users |
| `data/SHA256SUMS` | SHA-256 of the six PGLib-OPF v23.07 files |
| `verify.jl` | Checks 1-3 |
| `second_order.jl` | Check 4 |
| `polish.jl` | Rewrites a point file from an Ipopt re-solve started at the point it holds (polish options, no bound relaxation) |
| `src/common.jl` | Shared code: PGLib download and hash check, point reading, data comparison |
| `results/<instance>/` | Output of `run_all.sh` on our machine |
| `Project.toml`, `Manifest.toml` | Pinned Julia 1.12, PowerModels 0.21.7, JuMP 1.32.1, Ipopt.jl 1.17.0 (Ipopt 3.14.20) |

Conventions in the `.json.gz` files: per-unit on the case's `baseMVA`, angles in radians. The `.m.gz` files
follow MATPOWER (MW, MVAr, degrees). They are PowerModels' export of the parsed case, so they lack PGLib's
header comments and numbers can differ from the PGLib file in the last digit (check 1 reports the largest
difference, at most 5e-13). PowerModels' `parse_file` moves the reference bus of both case1888_rte variants
from bus 1320 to bus 1675, and the `.m.gz` files carry bus 1675 as reference. Tools that keep bus 1320 as
reference must rotate all angles by a constant before comparing.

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
