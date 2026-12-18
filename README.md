# pglib-opf-local-optima

Second AC-OPF local optima in six unmodified PGLib-OPF v23.07 cases, with solution files you can check yourself.

Each instance has a point **A** at PGLib's reported objective and a second local optimum **B** that costs more.
On the two 30,000-bus instances, B sits in a cluster of near-identical optima, published as **C** and **D**.
Every point is a local optimum of PowerModels.jl's `ACPPowerModel` OPF on the unmodified library file.

| Instance | Buses | A ($/h) | B ($/h) | Gap | Further points |
|---|---:|---:|---:|---:|---|
| case179_goc__sad | 179 | 762,532.53 | 788,698.51 | +3.43 % | |
| case1888_rte | 1,888 | 1,402,530.82 | 1,462,613.62 | +4.28 % | |
| case1888_rte__sad | 1,888 | 1,413,922.87 | 1,462,835.72 | +3.46 % | |
| case20758_epigrids | 20,758 | 2,618,635.68 | 2,640,136.03 | +0.82 % |  |
| case30000_goc | 30,000 | 1,142,331.57 | 1,487,045.13 | +30.18 % | C 1,487,020.92; D 1,487,014.08 |
| case30000_goc__sad | 30,000 | 1,309,978.80 | 1,317,260.73 | +0.56 % | C 1,317,280.18; D 1,317,269.27 |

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
3. **Survival.** Ipopt is warm-started from the point twice: with default options, and with polish options
   (`tol` 1e-9, `mu_init` 1e-6, `bound_push` and `bound_frac` 1e-8). The point survives if Ipopt returns the
   same objective to 1e-5 relative.
4. **Second order** (`second_order.jl`). The script polishes the point in PowerModels' model, then checks
   stationarity and LICQ on the active set. It also computes the spectrum of the reduced Hessian of the
   Lagrangian, repeated with interior generator Q fixed and same-bus output swaps removed.

`run_all.sh` runs all four checks on every point and writes the outputs to `results/`, which holds our own run.
Everything is computed in floating point; nothing is interval-certified, and no point is proven globally optimal.

The two 30,000-bus instances need several minutes per solve, and `second_order.jl` needs several GB of
memory on them. Continuous integration re-runs `verify.jl` on the instances up to 1,888 buses.

## Files

| Path | Contents |
|---|---|
| `points/<instance>/<X>.json.gz` | PowerModels result for point X: solution (bus `vm`, `va` and the power-balance duals `lam_kcl_r`, `lam_kcl_i`; generator `pg`, `qg`; branch flows `pf`, `qf`, `pt`, `qt`), objective, solver status, versions |
| `points/<instance>/<X>.m.gz` | The same point as a MATPOWER case, with the solution in the bus and gen tables, for non-Julia users |
| `data/SHA256SUMS` | SHA-256 of the six PGLib-OPF v23.07 files |
| `verify.jl` | Checks 1-3 |
| `second_order.jl` | Check 4 |
| `src/common.jl` | Shared code: PGLib download and hash check, point reading, data comparison |
| `results/<instance>/` | Output of `run_all.sh` on our machine |
| `Project.toml`, `Manifest.toml` | Pinned Julia 1.12, PowerModels 0.21.7, JuMP 1.32.1, Ipopt.jl 1.17.0 (Ipopt 3.14.20) |

Conventions: per-unit on the case's `baseMVA`, angles in radians. PowerModels' `parse_file` moves the reference
bus of both case1888_rte variants from bus 1320 to bus 1675. Tools that keep bus 1320 as reference must rotate
all angles by a constant before comparing.

## Contributing

Found another local optimum of one of these instances, or of any other unmodified PGLib-OPF case? Or a point
cheaper than A? Open a pull request that adds `points/<instance>/<X>.json.gz` and `.m.gz` in the same format,
and the output of `verify.jl` for it.

## Citation

TBD (arXiv note and Zenodo DOI).

## Licence

The solution points (`points/`) and check outputs (`results/`) are released under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (see `points/LICENSE`); the scripts under the
BSD 3-clause licence (see `LICENSE`). The network data inside the `.m.gz` files is PGLib-OPF's, under its own licence.
