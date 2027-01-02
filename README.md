# pglib-opf-local-optima

Further AC-OPF solutions in 15 unmodified PGLib-OPF v23.07 cases, with solution files you can check yourself.

The points and checks 1 to 4 are described in F. Geth, F. Pacaud and S. Mhanna, "Multiple local optima in eight
unmodified PGLib-OPF benchmark cases", [arXiv:2612.39036](https://arxiv.org/abs/2612.39036); see [Citation](#citation).
The six instances added on 25 Dec 2026 are not in version 1 of that note.

Each of the six instances first published has a point **A** at PGLib's reported objective (to the five digits PGLib prints) and a second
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

Points added on 25 Dec 2026, as `.json.gz` and `.m.gz` files only:
- seven levels on the two case1888_rte variants: **D**, **E** and **F** on case1888_rte, and
  **C**, **D**, **E** and **F** on case1888_rte__sad. All cost more than B. case1888_rte E and F and case1888_rte__sad E were
  found by cost-perturbed starts (solve with every generator cost multiplied by a random factor, then solve the true
  problem from that optimum) with POUNCE v0.24.1 on a scaled current-voltage model. The other four were found by restarting
  Ipopt from these, or from a point of the other variant. The `source` field of each `.json.gz` file says which.
  On cost profiles (as for E above) the path climbs, above the dearer end: case1888_rte C-D 6.8 $/h, C-E 63, D-E 64, B-F 309;
  case1888_rte__sad C-D 5.3, C-E 68, B-F 277. A profile gives evidence of a barrier, not a proof.

Also added on 25 Dec 2026, as `.json.gz` and `.m.gz` files only: 27 points on PEGASE cases, 21 of them besides A.
- Six more instances, each with A: case8387_pegase and its `__api` and `__sad` variants, case9241_pegase__sad,
  case13659_pegase and case13659_pegase__sad. Point **Aprime** of case8387_pegase__api is 39.73 $/h below A; both read
  5.2428e+06 at PGLib's five digits. **A1** to **A4** are numbered by cost.
- **A3** on case13659_pegase__api, 7.77 $/h above Aprime.
- **The levels are combinations of a few local switches.** On case8387_pegase and case8387_pegase__sad, one generator's
  reactive output changes by about 245 MVAr in each, a few nearby units compensate, and the voltages of a small pocket move
  (1 to 9 buses by more than 0.005 pu). The generators are 1030 (A1), 1264 (A2), 1290 (A3) and 1110 (A4). The other instances
  behave alike with other amounts, up to 516 MVAr on case8387_pegase__api and about 80 MVAr per unit on case13659_pegase
  and case13659_pegase__sad. Active power moves by less than 10 MW, except at A3 of case13659_pegase__sad (605 MW at generator 3633). Costs nearly add up: A1 and A2 of case8387_pegase
  cost 6.02 and 7.64 $/h, and a point with both switches costs 13.67 $/h. We found 46 levels on the six new instances. Published here are A, the cheapest point and roughly one point per switch;
  most combinations are left out. (Correction of 2 Jan 2027: this page said that a level of case13659_pegase__sad 3.87 $/h above A has no barrier to A. It has one of about 0.06 $/h, too narrow for the steps we had used. It is now A4.)
- **Barriers.** On cost profiles (as for E above, here mostly along the reactive output of the generator that switches) the path climbs,
  above the dearer end: case8387_pegase A-A1 4.2 $/h, A-A2 5.7, A-A3 6.9, A-A4 5.3; case8387_pegase__sad A-A1 4.1,
  A-A2 5.7, A-A3 6.9, A-A4 5.3; case8387_pegase__api Aprime-A1 1.4, A-A2 34.8, A1-A3 34.9; case9241_pegase__sad A-A1 8.1;
  case13659_pegase A-A2 2.0, A1-A2 5.7; case13659_pegase__sad A-A2 6.2, A1-A3 3.7. The profiles tried for A2 and A3 of
  case9241_pegase__sad and for A3 of case13659_pegase__api do not connect, so they give no barrier height. (Since 1 Jan 2027 there are profiles for each switch of case9241_pegase__sad by itself, and they do connect.)
- Most were found by cost-perturbed starts with POUNCE v0.24.1, on a polar or a scaled current-voltage model; the others by
  restarting Ipopt from another level or from the other variant's points. The `source` field of each `.json.gz` file says which.
  A1 of case9241_pegase__sad was reached from a point of case9241_pegase at 6,243,096.21, a level Francois Pacaud had found
  before. That instance was added on 1 Jan 2027, and the level is its A1.

Added on 1 Jan 2027, as `.json.gz` and `.m.gz` files only: nine more points on case13659_pegase__api, **A4** to **A12**, numbered by cost.
- **A4** is 9,385,563.31, the cheapest point known: 267.53 $/h below A and 148.14 $/h below Aprime. It reads 9.3856e+06 at PGLib's five digits,
  against the reported 9.3858e+06.
- All 14 points, and 17 more solutions that are listed but not published, are combinations of eight two-way switches. Each switch belongs to one
  branch with a negative series resistance. In A4 all eight are in the state that costs less.
- [docs/case13659_pegase__api.md](docs/case13659_pegase__api.md) has the switches, all 31 solutions, the barriers, how each point was found, and
  how to rebuild it with Ipopt alone.

Also added on 1 Jan 2027: case9241_pegase, with **A** and **A1** to **A8**, as `.json.gz` and `.m.gz` files only.
- Francois Pacaud found four of these levels first (A1, A5, A6, A8) and proposed that they are combinations of independent two-way switches.
- There are seven switches, and **all 128 combinations are solutions**. A is the cheapest of them. One switch changes the cost by only 0.01 to 0.03 $/h.
- `set_switches.jl` builds any combination from a known point with Ipopt alone, in a few minutes. The nine points here are A, one for each of the six larger switches, and the
  two other levels Francois Pacaud found.
- [docs/case9241_pegase.md](docs/case9241_pegase.md) has the switches, the barriers, and how each point was found.

Also added on 1 Jan 2027: **A4** to **A7** on case9241_pegase__sad, as `.json.gz` and `.m.gz` files only.
- This variant has seven two-way switches too, and again **all 128 combinations are solutions**, with A the cheapest. Six switches are those of case9241_pegase. The seventh is a pair of generators
  on one bus, always at opposite reactive limits. A to A7 cover every switch.
- [docs/case9241_pegase__sad.md](docs/case9241_pegase__sad.md) has the switches, the barriers, and how each point was found.

Also added on 1 Jan 2027: **A5** and **A6** on case8387_pegase and case8387_pegase__sad, and **A4**, **A5** and **A6** on case8387_pegase__api, as `.json.gz` and `.m.gz` files only.
- Each of the three variants has seven two-way switches, and **all 128 combinations of each are solutions**. A stays the cheapest on the first two, and Aprime on `__api`.
- The new numbers continue after the existing ones, so on these instances they are not in the order of cost.
- [docs/case8387_pegase.md](docs/case8387_pegase.md) has the switches, the barriers, and how each point was found.

Added on 2 Jan 2027: **A3**, **A4** and **A5** on case13659_pegase, and **A4** to **A7** on case13659_pegase__sad, as `.json.gz` and `.m.gz` files only.
- Every combination of the known switch states is a solution: 16 on the base and 32 on `__sad`. One more state, with a barrier of about 0.001 $/h, holds in all of them and is listed but not published. A is the cheapest on both.
- On `__sad`, one switch has nothing to do with negative resistance: two generators trade 600 MW. The likely cause is a surplus of reactive power.
- Three states were found only by setting each branch directly. The search had found every combination of the states it knew, so its list had looked complete.
- The new numbers continue after the existing ones, so they are not in the order of cost.
- [docs/case13659_pegase.md](docs/case13659_pegase.md) has the switches, the barriers, and how each point was found.

Also added on 2 Jan 2027: case9241_pegase__api, with **A**, **Aprime** and **A1** to **A8**, as `.json.gz` and `.m.gz` files only.
- **Aprime is 46.92 $/h below A**, the level that fits PGLib's reported cost. Seven two-way switches and a group of three generators with three states give 384 combinations. All are solutions, and 96 of them cost less than A.
- One switch, at branch 15302, costs 996 $/h and has a barrier of 792 $/h, the largest of any switch here.
- This instance needs stricter pivoting in Ipopt's linear solver and a tolerance of 1e-8. The scripts set both for it, and nothing changes for the other instances.
- [docs/case9241_pegase__api.md](docs/case9241_pegase__api.md) has the switches, the barriers, and how each point was found.

Every point is feasible and stationary (a KKT point) for PowerModels.jl's `ACPPowerModel` OPF on the unmodified
library file, to Ipopt's tolerance and with no bound relaxation (`bound_relax_factor` 0). The second-order necessary condition for a local minimum holds to rounding
at 105 of the 107 points and is inconclusive at two; see [What the checks establish](#what-the-checks-establish).
No point is an isolated minimum: each lies on a set of equal-cost solutions.

| Instance | Buses | A ($/h) | B ($/h) | Gap | Further points |
|---|---:|---:|---:|---:|---|
| case179_goc__sad | 179 | 762,532.54 | 788,698.54 | +3.43 % | |
| case1888_rte | 1,888 | 1,402,530.92 | 1,462,613.85 | +4.28 % | C 1,462,907.59; D 1,462,912.96; E 1,463,096.62; F 1,464,750.52 |
| case1888_rte__sad | 1,888 | 1,413,923.05 | 1,462,835.95 | +3.46 % | Aprime 1,413,918.11 (below A); C 1,463,210.18; D 1,463,222.44; E 1,463,375.71; F 1,465,055.59 |
| case8387_pegase | 8,387 | 2,771,392.34 | | | A1 2,771,398.36; A2 2,771,399.98; A3 2,771,406.79; A4 2,771,410.29; A5 2,771,402.32; A6 2,771,404.21 |
| case8387_pegase__api | 8,387 | 5,242,834.94 | | | Aprime 5,242,795.20 (below A); A1 5,242,796.05; A2 5,242,803.19; A3 5,242,827.67; A4 5,242,799.72; A5 5,242,803.70; A6 5,242,804.58 |
| case8387_pegase__sad | 8,387 | 2,803,852.54 | | | A1 2,803,858.94; A2 2,803,860.19; A3 2,803,866.94; A4 2,803,870.44; A5 2,803,862.53; A6 2,803,864.41 |
| case9241_pegase | 9,241 | 6,243,091.99 | | | A1 6,243,096.21; A2 6,243,097.36; A3 6,243,101.46; A4 6,243,106.88; A5 6,243,107.38; A6 6,243,114.58; A7 6,243,116.45; A8 6,243,129.98 |
| case9241_pegase__api | 9,241 | 7,067,860.65 | | | Aprime 7,067,813.73 (below A); A1 7,067,813.73; A2 7,067,814.17; A3 7,067,822.94; A4 7,067,823.10; A5 7,067,825.42; A6 7,067,831.82; A7 7,067,858.40; A8 7,068,810.08 |
| case9241_pegase__sad | 9,241 | 6,318,468.57 | | | A1 6,318,472.91; A2 6,318,490.71; A3 6,318,491.66; A4 6,318,474.11; A5 6,318,478.39; A6 6,318,486.46; A7 6,318,486.99 |
| case13659_pegase | 13,659 | 8,948,049.06 | | | A1 8,948,073.63; A2 8,948,081.32; A3 8,948,052.80; A4 8,948,056.64; A5 8,948,056.05 |
| case13659_pegase__api | 13,659 | 9,385,830.84 | | | Aprime 9,385,711.45 (below A); A1 9,385,861.25; A2 9,385,980.63; A3 9,385,719.23; below A: A4 9,385,563.31; A5 9,385,581.61; A6 9,385,589.44; A7 9,385,692.37; A8 9,385,730.95; A9 9,385,742.55; A10 9,385,817.33; above A: A11 9,385,833.44; A12 9,385,903.63 |
| case13659_pegase__sad | 13,659 | 9,042,198.49 | | | A1 9,042,221.43; A2 9,042,224.40; A3 9,042,270.77; A4 9,042,202.36; A5 9,042,247.87; A6 9,042,204.81; A7 9,042,214.92 |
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
   to 1e-8 relative. A change between 1e-8 and 1e-7 is reported as drift, because two levels can be that close; compare the states
   with `states.jl` then. Aprime and A1 of case9241_pegase__api are 3.8e-10 apart, and A3 and A4 there 2.3e-8. There the objective cannot tell the first two apart, but the voltages can (0.008 pu at bus 4398). Elsewhere the smallest gaps between two published points of an instance are 6.5e-8 (A4 and A5 of case13659_pegase), 8.0e-8 (A4 and A5 of case9241_pegase) and 8.3e-8 (A6 and A7 of case9241_pegase__sad).
   The limit was 1e-7 when the files in `results/` were written. Every polish restart there is within 1e-11, so no pass changes. Under the new
   limit, the default restart of case30000_goc B (5.8e-8) reads "drifts"; those of case30000_goc C and case30000_goc__sad B still go
   to D and C, to within 1e-7.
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

## Levels are combinations of switches

On the large PEGASE instances the levels are combinations of a few local groups of limits, whose costs nearly add up. Aprime, A, A1 and A2 of
case13659_pegase__api are two such switches: 119.39 $/h, 149.79 $/h, and both. Most are held by branches with a negative series resistance: with those
set to zero at 13 places, all 14 points of that instance lead to one solution. [docs/switches.md](docs/switches.md) has the evidence, including a test on 77
combinations predicted beforehand, and its limits.

```bash
julia --project=. states.jl case13659_pegase__api                        # which limits differ between the points, and what each costs
julia --project=. resistance_test.jl case13659_pegase__api candidates    # re-solve with r = 0 on the branches that feed generators
```

Both also accept a `.m.gz` file, to compare a new point with the published ones.

[docs/search.md](docs/search.md) says which of the PGLib files we searched, where nothing new was found, and how much such a search can miss.

## What the checks establish

All 107 points pass checks 1-3: the data match, the largest constraint violation is at most 3.2e-9, and the point
is stationary under the polish restart. Check 4 and the default restart differ by point (from `results/`):

| Instance | Point | LICQ | Second-order necessary condition | Near-zero eigenvalues left after removing exact symmetries | Default restart |
|---|---|---|---|---:|---|
| case179_goc__sad | A | holds | holds | 1 | stays |
| case179_goc__sad | B | holds | holds | 1 | stays |
| case1888_rte | A | holds | holds | 30 | stays |
| case1888_rte | B | holds | holds | 27 | stays |
| case1888_rte | C | holds | holds | 27 | moves to A |
| case1888_rte | D | holds | holds | 27 | moves to A |
| case1888_rte | E | holds | holds | 28 | moves to C |
| case1888_rte | F | holds | holds | 28 | moves to A |
| case1888_rte__sad | A | holds | holds | 30 | stays |
| case1888_rte__sad | B | holds | holds | 27 | stays |
| case1888_rte__sad | Aprime | holds | holds | 30 | moves to A |
| case1888_rte__sad | C | holds | holds | 27 | moves to A |
| case1888_rte__sad | D | holds | holds | 27 | moves to A |
| case1888_rte__sad | E | holds | holds | 27 | moves to C |
| case1888_rte__sad | F | holds | holds | 27 | moves to A |
| case8387_pegase | A | fails | holds | 7 | stays |
| case8387_pegase | A1 | fails | holds | 7 | moves to A |
| case8387_pegase | A2 | fails | holds | 7 | moves to A |
| case8387_pegase | A3 | fails | holds | 7 | moves to A |
| case8387_pegase | A4 | fails | holds | 7 | moves to A |
| case8387_pegase | A5 | fails | holds | 7 | moves to A |
| case8387_pegase | A6 | fails | holds | 7 | moves to A |
| case8387_pegase__api | A | fails | holds | 12 | stays |
| case8387_pegase__api | Aprime | fails | holds | 12 | stays |
| case8387_pegase__api | A1 | fails | holds | 12 | moves to Aprime |
| case8387_pegase__api | A2 | fails | holds | 12 | stays |
| case8387_pegase__api | A3 | fails | holds | 12 | moves to 5,242,826.90 |
| case8387_pegase__api | A4 | fails | holds | 12 | moves to Aprime |
| case8387_pegase__api | A5 | fails | holds | 12 | moves to Aprime |
| case8387_pegase__api | A6 | fails | holds | 12 | moves to Aprime |
| case8387_pegase__sad | A | fails | holds | 6 | stays |
| case8387_pegase__sad | A1 | fails | holds | 6 | moves to A |
| case8387_pegase__sad | A2 | fails | holds | 6 | stays |
| case8387_pegase__sad | A3 | fails | holds | 6 | stays |
| case8387_pegase__sad | A4 | fails | holds | 6 | stays |
| case8387_pegase__sad | A5 | fails | holds | 6 | stays |
| case8387_pegase__sad | A6 | fails | holds | 6 | stays |
| case9241_pegase | A | fails | holds | 9 | stays |
| case9241_pegase | A1 | fails | holds | 9 | moves to A |
| case9241_pegase | A2 | fails | holds | 9 | moves to A |
| case9241_pegase | A3 | fails | holds | 9 | moves to A |
| case9241_pegase | A4 | fails | holds | 9 | moves to A |
| case9241_pegase | A5 | fails | holds | 9 | moves to A |
| case9241_pegase | A6 | fails | holds | 9 | moves to A |
| case9241_pegase | A7 | fails | holds | 9 | moves to A1 |
| case9241_pegase | A8 | fails | holds | 9 | moves to A |
| case9241_pegase__api | A | fails | holds | 15 | no solution |
| case9241_pegase__api | Aprime | fails | holds | 15 | no solution |
| case9241_pegase__api | A1 | fails | holds | 15 | no solution |
| case9241_pegase__api | A2 | fails | holds | 15 | no solution |
| case9241_pegase__api | A3 | fails | holds | 15 | no solution |
| case9241_pegase__api | A4 | fails | holds | 15 | no solution |
| case9241_pegase__api | A5 | fails | holds | 15 | no solution |
| case9241_pegase__api | A6 | fails | holds | 15 | no solution |
| case9241_pegase__api | A7 | fails | holds | 15 | no solution |
| case9241_pegase__api | A8 | fails | holds | 15 | no solution |
| case9241_pegase__sad | A | fails | holds | 5 | stays |
| case9241_pegase__sad | A1 | fails | holds | 5 | moves to A |
| case9241_pegase__sad | A2 | fails | holds | 5 | moves to A |
| case9241_pegase__sad | A3 | holds | holds | 5 | moves to A |
| case9241_pegase__sad | A4 | fails | holds | 5 | moves to A |
| case9241_pegase__sad | A5 | fails | holds | 5 | moves to A |
| case9241_pegase__sad | A6 | fails | holds | 5 | moves to A |
| case9241_pegase__sad | A7 | fails | holds | 5 | moves to A |
| case13659_pegase | A | fails | holds | 167 | stays |
| case13659_pegase | A1 | fails | holds | 167 | moves to A |
| case13659_pegase | A2 | fails | holds | 167 | moves to A |
| case13659_pegase | A3 | fails | holds | 167 | moves to A |
| case13659_pegase | A4 | fails | holds | 167 | moves to A |
| case13659_pegase | A5 | fails | holds | 167 | moves to A |
| case13659_pegase__api | A | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | Aprime | fails | holds | 169 | moves to A |
| case13659_pegase__api | A1 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A2 | fails | holds | 169 | moves to A |
| case13659_pegase__api | A3 | fails | holds | 169 | moves to A |
| case13659_pegase__api | A4 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A5 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A6 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A7 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A8 | fails | holds | 169 | moves to Aprime |
| case13659_pegase__api | A9 | fails | holds | 169 | stays |
| case13659_pegase__api | A10 | fails | holds | 172 | moves to Aprime |
| case13659_pegase__api | A11 | fails | holds | 172 | moves to A |
| case13659_pegase__api | A12 | fails | holds | 169 | moves to A |
| case13659_pegase__sad | A | fails | holds | 153 | stays |
| case13659_pegase__sad | A1 | fails | holds | 153 | moves to A |
| case13659_pegase__sad | A2 | fails | holds | 153 | moves to A |
| case13659_pegase__sad | A3 | fails | holds | 153 | moves to A |
| case13659_pegase__sad | A4 | fails | holds | 153 | moves to A |
| case13659_pegase__sad | A5 | fails | holds | 153 | moves to A |
| case13659_pegase__sad | A6 | fails | holds | 153 | moves to A |
| case13659_pegase__sad | A7 | fails | holds | 153 | moves to A |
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
same bus are factored out. Everywhere else `second_order.jl` does not establish the sufficient condition. The table
reports `second_order.jl` at Ipopt's barrier solution; for some instances,
[a crossover to the exact active set](#certification-after-crossover) changes some of these entries.

- **No bound relaxation.** By default Ipopt relaxes every bound by 1e-8 relative (`bound_relax_factor`). The
  scripts set that factor to 0, and the points were written by `polish.jl` with it at 0, so every variable is
  within its bounds as the instance states them. What check 2 still reports is the residual
  of a power-balance equation (at most 9.7e-10), except at four points where a squared thermal limit is exceeded by more: A3 of
  case8387_pegase__api (3.2e-9) and A, A1 and A2 of case8387_pegase__sad (at most 2.9e-9). With the default factor Ipopt returns objectives 4e-9 to 2e-7 lower, by using the relaxed bounds.
  The points added on 20 Dec 2026 were found with the default factor and re-solved by `polish.jl` like the others;
  their `pglib_opf_<instance>_<X>.m.gz` files still hold the point as found, 7e-9 to 2.1e-7 cheaper in relative terms.
- **Twelve points are certified to a looser tolerance.** The ten of case9241_pegase__api were polished with `tol` 1e-8, because Ipopt stalls at about 4e-9 there
  ([docs/case9241_pegase__api.md](docs/case9241_pegase__api.md#this-instance-needs-stricter-solver-settings)). Their stationarity residuals are 6.8e-7 to 3.2e-6. The other two are on larger instances. From A of case30000_goc__sad, Ipopt with `tol` 1e-9 and no
  bound relaxation ends `ALMOST_LOCALLY_SOLVED` (its acceptable tolerance) at the same point on every restart;
  with `tol` 1e-8 it ends `LOCALLY_SOLVED` at an objective 3e-10 higher. A of case20758_epigrids__api also ends
  `ALMOST_LOCALLY_SOLVED` under `polish.jl` and the polish restart. Both files hold the `tol` 1e-9 result, with that
  status recorded, and `second_order.jl` measures stationarity residuals of 4.0e-6 and 2.4e-6 there against
  1.3e-7 or less at 94 of the 95 points that remain (the cost gradient is of order 6e3 to 1.4e4). The exception is A1 of case9241_pegase with 1.4e-6: its file
  is `LOCALLY_SOLVED`, but the polish restart from it ends `ALMOST_LOCALLY_SOLVED`, 1.9e-9 (relative) higher. After crossover its residual is 8.0e-13. The other 105 points end
  `LOCALLY_SOLVED`.
- **Not strict minima.** The reduced Hessian has eigenvalues that are zero to rounding at every point. Some are
  exact symmetries (reactive power, or equal-cost active power, moved between generators on one bus); outside
  case30000_goc__sad B to F and case20758_epigrids__api B others remain after those are removed. On case179_goc__sad the
  objective is unchanged, to all printed digits, when the reactive output of generator 2 is fixed up to 0.2 pu
  away from its value at A or B and the rest re-optimised. Each file is therefore one representative of a set of
  equal-cost solutions, and another solver run can return different generator outputs at the same objective.
  case30000_goc has 2,244 zero-cost generators out of 3,526, and a default Ipopt restart from its point B moves
  outputs by up to 6.2 MW while the objective changes by 6e-8 relative.
- **Why LICQ fails on the instances added on 20 Dec 2026.** (Not analysed for those added on 25 Dec 2026, on which the crossover was not run either, except case8387_pegase and its variants, case9241_pegase__sad, case13659_pegase and case13659_pegase__sad; the reasons, and that on case9241_pegase__api, are in [docs/case8387_pegase.md](docs/case8387_pegase.md) , [docs/case13659_pegase.md](docs/case13659_pegase.md) and [docs/case9241_pegase__api.md](docs/case9241_pegase__api.md#checks).) The reasons differ: duplicate branches on one, the activity tolerance on
  the other.
  - case20758_epigrids__api: three pairs of identical parallel branches (7354/7355, 17181/17182, 17176/17177) are
    at their thermal limits, so the two limit rows of each pair are identical once the flows are eliminated. This is
    structural, and LICQ still fails after crossover.
  - case13659_pegase__api: LICQ fails only because of the activity tolerance (1e-6). Buses 7509 and 3550 are dead ends
    carrying only a shunt (`bs` 0.0019 and 0.0021), both attached to bus 7576, so fixing the voltage of one determines
    the other. The voltage of bus 7509 is at its 1.1 upper bound; that of bus 3550 is 4.7e-7 below it, so
    `second_order.jl` counts both bounds as active. After crossover the bound at bus 3550 is inactive and LICQ
    holds at all 14 points.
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
  - On case13659_pegase__api, A, A1, A4, A5, A6, A7, A8 and A10 go to Aprime's objective, and Aprime, A2, A3, A11 and A12 to A's.
    A9 stays.
  - On case9241_pegase, A stays, A7 goes to A1's objective, and the others to A's.
  - On case9241_pegase__sad, A stays, and the others go to A's.
  - On case9241_pegase__api the default restart fails at all ten points: the linear solver is not accurate enough. With stricter pivoting as the only change it converges from all ten: A, Aprime, A3, A4 and A7 stay, A1, A2, A5 and A6 go to Aprime, and A8 to an unpublished solution.
  - On case8387_pegase, A stays and the others go to A's. On Sleiman Mhanna's machine the restart from A ended at 2,771,402.32, the cost of A5. On case8387_pegase__api, A4, A5 and A6 go to Aprime's. On case8387_pegase__sad, A1 goes to A's and A5 and A6 stay.
  - On case13659_pegase and case13659_pegase__sad, A stays and the others go to A's.
  - On the instances added on 25 Dec 2026, most points other than A go to A's objective. A3 of case8387_pegase__api goes to
    5,242,826.90, 0.77 $/h below it, which is not published here.
- **How the points were found is not part of this repository.** The scripts verify the points; they do not
  regenerate them from a documented starting point. `polish.jl` only re-solves from a point already in the
  file, which is how the current files were written. Each point added on 20 Dec 2026 is a partial exception: the
  header of its `pglib_opf_<instance>_<X>.m.gz` file states the run that found it, namely the formulation, the
  per-unit base, the form of the thermal limit, the starting point and the Ipopt options.

## Certification after crossover

This section was added after version 1 of the arXiv note, which reports checks 1 to 4 only.

`second_order.jl` works at Ipopt's barrier solution and guesses the active set from a tolerance. `src/certify_kkt.jl`
adds a crossover: it solves the KKT equations of a guessed active set by Newton, adds violated constraints and drops
those with a wrong-sign multiplier until the set settles, then tests LICQ and counts the eigenvalues of the reduced
Hessian from matrix inertia. We ran it on case1888_rte, case8387_pegase and its two variants, case9241_pegase and its two variants, case13659_pegase and its two variants, and both case20758_epigrids variants, from the
polished Ipopt solution at each point (`certify(model; from_jump = true)`):

| Instance | Point | Stationarity (relative) | Feasibility | LICQ | Negative | Flat | Of which same-bus swaps |
|---|---|---:|---:|---|---:|---:|---:|
| case1888_rte | A | 1.2e-12 | 4.3e-12 | holds | 0 | 34 | 4 † |
| case1888_rte | B | 2.1e-12 | 1.0e-11 | holds | 0 | 31 | 4 † |
| case1888_rte | C | 3.5e-12 | 4.5e-12 | holds | 0 | 31 | 4 † |
| case8387_pegase | A | 1.8e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase | A1 | 1.9e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase | A2 | 1.7e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase | A3 | 1.5e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase | A4 | 1.5e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase | A5 | 1.1e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase | A6 | 2.0e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__api | A | 2.2e-12 | 5.5e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | Aprime | 2.0e-12 | 5.1e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | A1 | 2.2e-12 | 5.5e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | A2 | 1.7e-12 | 5.5e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | A3 | 1.5e-12 | 1.3e-10 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | A4 | 1.9e-12 | 5.1e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | A5 | 1.5e-12 | 5.5e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__api | A6 | 1.5e-12 | 5.5e-11 | fails by 1 row | 0 | 10 | 0 † |
| case8387_pegase__sad | A | 1.2e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__sad | A1 | 1.7e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__sad | A2 | 1.9e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__sad | A3 | 1.9e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__sad | A4 | 2.3e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__sad | A5 | 2.0e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case8387_pegase__sad | A6 | 1.5e-12 | 1.3e-10 | fails by 1 row | 0 | 4 | 0 † |
| case9241_pegase | A | 8.0e-13 | 2.7e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase | A1 | 8.0e-13 | 2.9e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase | A2 | 6.9e-13 | 2.7e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase | A3 | 8.1e-13 | 2.2e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase | A4 | 8.7e-13 | 3.2e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase | A5 | 8.0e-13 | 2.3e-11 | holds | 0 | 9 | 0 † |
| case9241_pegase | A6 | 8.0e-13 | 3.1e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase | A7 | 8.0e-13 | 2.6e-11 | holds | 0 | 9 | 0 † |
| case9241_pegase | A8 | 9.1e-13 | 2.6e-12 | holds | 0 | 9 | 0 † |
| case9241_pegase__api | A | 5.6e-11 | 2.8e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | Aprime | 2.6e-11 | 2.7e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A1 | 4.2e-11 | 2.5e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A2 | 3.2e-11 | 3.3e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A3 | 3.9e-11 | 2.5e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A4 | 3.2e-11 | 2.3e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A5 | 3.7e-11 | 2.6e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A6 | 2.7e-11 | 3.1e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A7 | 1.8e-10 | 3.1e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__api | A8 | 4.5e-11 | 2.8e-12 | fails by 5 rows | 0 | 10 | 0 † |
| case9241_pegase__sad | A | 8.2e-13 | 2.6e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A1 | 7.4e-13 | 2.7e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A2 | 1.0e-12 | 2.7e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A3 | 8.9e-13 | 2.8e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A4 | 9.8e-13 | 2.9e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A5 | 1.2e-12 | 3.0e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A6 | 9.5e-13 | 2.5e-12 | holds | 0 | 4 | 0 † |
| case9241_pegase__sad | A7 | 7.5e-13 | 2.7e-12 | holds | 0 | 4 | 0 † |
| case13659_pegase | A | 6.5e-13 | 3.4e-12 | fails by 3 rows | 0 | 168 | 0 † |
| case13659_pegase | A1 | 5.2e-13 | 7.0e-11 | fails by 3 rows | 0 | 168 | 0 † |
| case13659_pegase | A2 | 5.1e-13 | 5.2e-11 | fails by 5 rows | 0 | 168 | 0 † |
| case13659_pegase | A3 | 8.7e-13 | 4.5e-12 | fails by 3 rows | 0 | 168 | 0 † |
| case13659_pegase | A4 | 6.1e-12 | 3.2e-11 | fails by 3 rows | 0 | 168 | 0 † |
| case13659_pegase | A5 | 5.9e-13 | 2.2e-11 | fails by 3 rows | 0 | 168 | 0 † |
| case13659_pegase__api | A | 9.3e-13 | 2.6e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | Aprime | 5.3e-13 | 2.4e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A1 | 9.9e-13 | 3.1e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A2 | 8.8e-13 | 2.5e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A3 | 6.2e-13 | 2.9e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A4 | 7.1e-13 | 2.6e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A5 | 6.3e-13 | 2.7e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A6 | 6.8e-13 | 2.6e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A7 | 7.5e-13 | 2.8e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A8 | 8.3e-13 | 3.8e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A9 | 8.9e-13 | 2.8e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__api | A10 | 5.7e-13 | 2.7e-12 | holds | 0 | 172 | 0 † |
| case13659_pegase__api | A11 | 6.7e-13 | 3.1e-12 | holds | 0 | 172 | 0 † |
| case13659_pegase__api | A12 | 7.5e-13 | 2.6e-12 | holds | 0 | 169 | 0 † |
| case13659_pegase__sad | A | 1.1e-12 | 2.5e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A1 | 9.7e-13 | 2.7e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A2 | 9.4e-13 | 2.5e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A3 | 7.4e-13 | 2.6e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A4 | 7.4e-13 | 2.3e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A5 | 8.5e-13 | 2.6e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A6 | 7.8e-13 | 3.1e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case13659_pegase__sad | A7 | 1.1e-12 | 3.0e-12 | fails by 3 rows | 0 | 153 | 0 † |
| case20758_epigrids | A | 4.9e-12 | 1.7e-11 | holds | 0 | 707 | 707 |
| case20758_epigrids | B | 4.1e-12 | 1.7e-11 | holds | 0 | 710 | 710 |
| case20758_epigrids__api | A | 5.1e-12 | 3.3e-11 | fails by 4 rows | 0 | 1191 | 1191 |
| case20758_epigrids__api | B | 1.4e-11 | 2.6e-11 | fails by 4 rows | 0 | 1113 | 1113 † |

† Swap count from `second_order.jl` (`results/`), not recounted after crossover.

- **case20758_epigrids and case20758_epigrids__api: strict up to the symmetries.** Every flat direction is an equal-cost
  swap between generators on one bus, so the points are strict local minima once those swaps are factored out. The two
  near-zero eigenvalues that `second_order.jl` leaves at A and B of case20758_epigrids and at A of the `__api` variant come
  from generators that Ipopt leaves just short of a reactive limit; they are gone after crossover. At B of the
  `__api` variant the conclusion also relies on the swap count in `results/`.
- **case1888_rte and case13659_pegase__api: flat, but not strict.** The flat eigenvalues are zero to rounding (at most 1e-11,
  the next ones being about 2e-3 and 2e-2), and most are not same-bus swaps. They move reactive power and voltages, not
  active power. Steps of 1e-3 and 1e-2 along them, followed by a re-solve of the KKT equations, change the cost by less
  than 1e-13 relative and keep the multiplier signs (some 1e-2 steps at A and C of case1888_rte cross a nearby
  inactive bound; no 1e-3 step does). We tested every flat direction on case1888_rte and random
  combinations on case13659_pegase__api (A, Aprime, A1 and A2). This indicates non-strict local minima on a set of equal-cost KKT
  points. The slightly negative eigenvalues in `results/` for case1888_rte A and B (down to -2e-6) vanish after crossover.
- **case9241_pegase and case9241_pegase__sad: flat, and not examined further.** Nine flat directions remain at every point of the first and four of the second. They were not stepped along. The result needs `mult_tol` 1e-10: with
  1e-8 about 160 constraints count as weakly active and the test cannot decide.
- **case9241_pegase__api: no negative curvature, flat directions not examined further.** LICQ fails by five rows, for reasons in the data ([docs/case9241_pegase__api.md](docs/case9241_pegase__api.md#checks)), so the multipliers are not unique.
  The crossover did not converge with the default options. It does with `scaled`, `maxdrop` 3 and `colshift` of `src/certify_kkt.jl`, which `crossover.jl` uses for this instance only. With `colshift` case9241_pegase does not converge, so these are not new defaults.
- **case8387_pegase and its variants: no negative curvature, with two reservations.** LICQ fails by one row, for reasons in the data
  ([docs/case8387_pegase.md](docs/case8387_pegase.md#checks)), so the multipliers are not unique. On the base and `__api` the crossover keeps a few constraints active (five, and two or three) whose multiplier has the wrong
  sign, so the multipliers it used are not valid ones there; Ipopt's are, and `second_order.jl` finds no negative curvature with them. On `__api` the crossover does not converge with
  `mult_tol` 1e-8 or 1e-10 and does with 1e-7, which `crossover.jl` now tries last. That counts more constraints as weakly active, so the space searched for negative curvature is larger.
- **case13659_pegase and case13659_pegase__sad: no negative curvature, flat directions not examined further.** LICQ fails by three rows (five at A2 of the base), because identical generators with identical transformers on one bus are at the
  same limits ([docs/case13659_pegase.md](docs/case13659_pegase.md#checks)). So the multipliers are not unique.
- **Strict complementarity** holds on case1888_rte and case13659_pegase__api. On case20758_epigrids (A, B) and its `__api`
  variant (A, B), generators 329 to 334, all on bus 58659, sit at zero output with a zero multiplier. The curvature is
  positive along these directions.
- **LICQ on case20758_epigrids__api** fails by four rows: branches 7354/7355 at both ends, 17176/17177 and 17181/17182 at one
  end each. The multipliers are therefore not unique; the eigenvalue counts use the ones the crossover returned.
- **Nearly dependent rows.** Active rows that are independent of the others by less than 1e-7 are left out before eigenvalues are counted, and the
  output says how many. Rounding decided whether the factorization counted them, which could give a count of -1 (seen on
  case8387_pegase__sad). Leaving a row out only enlarges the space that is searched for negative curvature. The counts in the table above do not change.
- **Tolerance.** A of case20758_epigrids__api needs `mult_tol = 1e-10`. The default 1e-8 is relative to the largest
  multiplier (8e5 there), so bounds with wrong-sign multipliers are kept and the crossover does not converge. For the same
  reason the default labels five reactive limits at B of case20758_epigrids as weakly active and prints 715 near-flat
  directions; the table uses the crossover's own active set.

The packages `src/certify_kkt.jl` needs are pinned in `Project.toml`, at the versions used for these runs. `julia --project=. crossover.jl <instance> [point ...]`
repeats them, trying `mult_tol` 1e-10 and then 1e-7 where 1e-8 does not settle. Apart from the `crossover*.txt` files in `results/case8387_pegase*/`, `results/case9241_pegase*/` and `results/case13659_pegase*/`, the outputs, and the scripts for
the swap counts and the steps along flat directions, are not in the repository. Like the other checks, this is floating-point evidence, not a proof.

## Files

| Path | Contents |
|---|---|
| `points/<instance>/<X>.json.gz` | PowerModels result for point X: solution (bus `vm`, `va` and the power-balance duals `lam_kcl_r`, `lam_kcl_i`; generator `pg`, `qg`; branch flows `pf`, `qf`, `pt`, `qt`), objective, solver status, versions |
| `points/<instance>/<X>.m.gz` | The same point as a MATPOWER case written by PowerModels, with the solution in the bus and gen tables (MW, MVAr, degrees), for non-Julia users |
| `points/<instance>/pglib_opf_<instance>_<X>.m.gz` | Points added on 20 Dec 2026 only: the PGLib file, line for line, with the point written in: bus VM, VA; gen PG, QG, and VG = the solved VM of the generator's bus; branch flows PF, QF, PT, QT as columns 14-17; the objective as `mpc.f`. A header states how the point was found and what the checks found. After `gunzip` it runs as is in MATLAB/MATPOWER (the function name matches the file name) |
| `data/SHA256SUMS` | SHA-256 of the 15 PGLib-OPF v23.07 files |
| `verify.jl` | Checks 1-3 |
| `second_order.jl` | Check 4 |
| `crossover.jl` | Crossover certificate (`src/certify_kkt.jl`) for the points of an instance, or for a point file |
| `states.jl` | Which limits differ between points, the switches they form, and the cost of each state |
| `resistance_test.jl` | Re-solves from every point with negative branch resistances set to zero |
| `set_switches.jl` | Builds a chosen combination of switches from a known point |
| `docs/case13659_pegase.md`, `docs/case13659_pegase__api.md`, `docs/case8387_pegase.md`, `docs/case9241_pegase.md`, `docs/case9241_pegase__api.md`, `docs/case9241_pegase__sad.md` | The switches of that instance, all solutions found, and how |
| `docs/search.md`, `results/search/` | What was searched and not found, with the number of starts for each PGLib file; the list of branches with negative resistance |
| `docs/switches.md`, `docs/provenance.md` | Evidence for the switches; how to record how a point was found |
| `polish.jl` | Rewrites a point file from an Ipopt re-solve started at the point it holds (polish options, no bound relaxation) |
| `src/certify_kkt.jl` | Crossover to the exact active set, then LICQ and second-order test, for any JuMP model |
| `src/common.jl` | Shared code: PGLib download and hash check, point reading, data comparison |
| `results/<instance>/` | Output of `run_all.sh` on our machine; `verify_<X>.txt` is `verify.jl` run on one added point |
| `Project.toml`, `Manifest.toml` | Pinned Julia 1.12, PowerModels 0.21.7, JuMP 1.32.1, Ipopt.jl 1.17.0 (Ipopt 3.14.20); for `src/certify_kkt.jl`, MadNLP 0.12.0, NLPModels 0.21.12, NLPModelsJuMP 0.16.0, Arpack.jl 0.5.4 |

Conventions in the `.json.gz` files: per-unit on the case's `baseMVA`, angles in radians. The `.m.gz` files
follow MATPOWER (MW, MVAr, degrees). They are PowerModels' export of the parsed case, so they lack PGLib's
header comments and numbers can differ from the PGLib file in the last digit (check 1 reports the largest
difference, at most 1.8e-12). PowerModels' `parse_file` moves the reference bus of both case1888_rte variants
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
and the output of `verify.jl` and `second_order.jl` for it. Say how it was found, as described in
[docs/provenance.md](docs/provenance.md), and run `states.jl` with the new file to see in which limits it differs from the published points:
an objective within 1e-7 of a published one can still be another solution.

## Citation

If you use these points or scripts, please cite the note:

> F. Geth, F. Pacaud and S. Mhanna, "Multiple local optima in eight unmodified PGLib-OPF benchmark cases,"
> arXiv:2612.39036, 2026. <https://arxiv.org/abs/2612.39036>

```bibtex
@misc{geth2026multiple,
  author        = {Geth, Frederik and Pacaud, Fran{\c{c}}ois and Mhanna, Sleiman},
  title         = {Multiple local optima in eight unmodified {PGLib-OPF} benchmark cases},
  year          = {2026},
  eprint        = {2612.39036},
  archivePrefix = {arXiv},
  primaryClass  = {math.OC},
  doi           = {10.48550/arXiv.2612.39036},
  url           = {https://arxiv.org/abs/2612.39036}
}
```

Version 1 of the note (23 Dec 2026) describes this repository at commit `d09a84a`. The points and the outputs in
`results/` have not changed since that commit. The repository has no archived release or DOI of its own yet.

## Licence

The solution points (`points/`) and check outputs (`results/`) are released under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (see `points/LICENSE`); the scripts under the
BSD 3-clause licence (see `LICENSE`). The network data inside the `.m.gz` files is PGLib-OPF's, under its own licence.
