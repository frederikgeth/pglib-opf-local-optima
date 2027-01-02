# What we searched, and what we did not find

Most of the points on the instance pages linked from [switches.md](switches.md) come from one search, run from 27 to 31 Dec 2026, or from setting the switches that it revealed. This page records the rest: where the search found nothing new, which solutions we left out, and what went wrong.

**A search that finds one solution does not show that there is only one.** On instances with several known solutions, this same search missed many of them (below).

## Where we looked

13,473 starts on 162 of the 198 PGLib-OPF v23.07 files: all networks with at least 89 buses, except case118_ieee and case200_activ. Every solve used POUNCE v0.24.1 without bound relaxation. Every end point was then solved again with Ipopt in the unmodified polar model.
Two solutions count as different here if their costs differ by more than 1e-7 (relative).

| Networks | Files | Starts | Ended at a solution | Files with one cost level | Files with more |
|---|---:|---:|---:|---:|---|
| PEGASE, 8,387 to 13,659 buses | 9 | 4,794 | 4,511 | 0 | 9 |
| PEGASE, 89 to 2,869 buses | 9 | 1,475 | 1,448 | 9 | 0 |
| RTE | 24 | 4,116 | 3,885 | 21 | 3: case1888_rte, case1888_rte__sad, case2848_rte__sad |
| Polish | 24 | 1,135 | 1,135 | 24 | 0 |
| GOC | 57 | 1,139 | 910 | 53 | 3: case179_goc__sad, case30000_goc, case30000_goc__sad |
| EPIGRIDS | 15 | 198 | 191 | 13 | 1: case20758_epigrids |
| SDET | 9 | 216 | 216 | 9 | 0 |
| SNEM | 6 | 160 | 95 | 4 | 2: case1803_snem, case1803_snem__sad |
| IEEE, PSERC | 9 | 240 | 240 | 9 | 0 |
| **All** | 162 | 13,473 | 12,631 | 142 | 18 |

`results/search/starts.tsv` has the numbers for each file.

- **On 142 files every solved start ended at one cost.** That includes all Polish, SDET, IEEE and PSERC networks, the PEGASE networks up to 2,869 buses, and all RTE files except three.
- **On two files no start was confirmed**: case30000_goc__api and case78484_epigrids__api. Ipopt ran out of time in six of the seven starts.
- **The largest networks were hardly searched.** Above 19,000 buses there are 2 to 13 starts per file.
- **1,139 starts on the GOC networks gave 910 solutions.** Most of the others reached the time limit.
- **842 starts gave no confirmed solution.** In 511 the search itself failed. In 158 Ipopt ended at a known cost, but moved a generator by more than 1 MW. In 173 Ipopt did not finish. 161 of those are on case9241_pegase__api, where
  the default linear solver settings are not accurate enough ([case9241_pegase__api.md](case9241_pegase__api.md)). The search had ended within 1e-6 (relative) of a known cost in 167 of the 173. The other six are on the two files without a confirmed solution.

## How much can such a search miss?

On two instances with many published points we can count. These starts used no known solution: flat or random starts, changed costs or loads, other scaling or solver options.

| Instance | Starts | Published points reached | Not reached |
|---|---:|---|---|
| case1888_rte | 318 | A (175 times), B (137), E (2) | C, D, F, G, H, I |
| case1888_rte__sad | 163 | A (84), B (69), Aprime (5), E (2) | C, D, F, G, H, I, J |

The search also made starts from known solutions of these two files. They ended at most of the others, but that says little, because many began there. So on the 142 files with one cost level, other solutions may well exist.

**Solutions of equal cost were not told apart.** Two solutions within 1e-7 count as one here. On case9241_pegase__api, Aprime and A1 are 4e-10 apart.

## What worked on the large PEGASE networks

4,794 starts on the nine files of case8387, case9241 and case13659_pegase gave 190 cost levels that we had not seen before. By the kind of start that first reached each:

| Kind of start | Starts | New levels | Per 100 starts |
|---|---:|---:|---:|
| Two known solutions mixed around a generator that differs | 1,671 | 102 | 6.1 |
| From a solution of the sister file (base, `__api`, `__sad`) | 770 | 53 | 6.9 |
| Flat start, other solver options | 149 | 19 | 12.8 |
| Solved with changed loads first | 385 | 6 | 1.6 |
| One to three generators forced to another reactive output | 362 | 3 | 0.8 |
| Solved with changed costs first | 223 | 2 | 0.9 |
| Two known solutions mixed around a random bus | 629 | 2 | 0.3 |
| Voltage pockets forced, or scaling by area | 275 | 2 | 0.7 |
| Five other kinds | 330 | 0 | 0 |

One level could not be attributed. **This does not rank the methods.** They ran at different times, and the first two need solutions that others had found.

**Setting the switches directly was far more effective.** We have saved 1,127 solutions that were not public before. 738 of them were reached only that way, and 389 by the search.

## Where this kind of switch can occur

`results/search/negative_r_scan.py` looks in every PGLib file for generators that a single branch with negative resistance alone connects, which is what holds most switches. 13 networks have branches with r < 0. Only three have such generators:
**case8387_pegase (10 branches), case9241_pegase (10) and case13659_pegase (13)**, the same in all variants. All nine files now have a page here or are covered by one. So in PGLib v23.07 we expect no further network with this mechanism. Other
mechanisms are not ruled out: case1888_rte has no such branch, and nine published points.

## Solutions we left out

Seven solutions on four files are not proposed as points, because what separates them is small. Each is feasible to 2.2e-10 or better, and the crossover finds no negative curvature. MadNLP returns to each from both starts we tried. `second_order.jl` was not run on them.

| File | Costs ($/h) | Climb ($/h) | What differs |
|---|---|---:|---|
| case1803_snem | 98,334.56 and 98,334.61 | 0.17 | Generators 95 and 96, at neighbouring buses, have equal limits and costs. One runs at its limit of 340 MW, the other at 251 MW |
| case1803_snem__sad | 106,337.78 and 106,337.83 | 0.15 | The same two; 340 and 255 MW |
| case2848_rte__sad | 1,288,963.94 and 1,288,965.76 | 0.32 | Generator 450 at its lower limit (4.2 MW) or its upper limit (21 MW) |
| case30000_goc__sad | 1,317,270.74 | 1.79 | One more in the group of B to F, which lie within 20 $/h |

The climb is above the dearer of the two, on a path that moves one generator output and re-optimizes the rest. For case30000_goc__sad it is towards C. Ipopt with default options goes from the dearer to the cheaper one on the first three files.
There the pairs are not caused by negative resistance: the networks have none. Two equal generators, or one small generator, at either end of a range is enough.

## Two traps

**A wrong limit looks like a local optimum.** On case6468_rte__api and case6515_rte__api all 64 starts in current-voltage (IVR) variables ended 13.07 and 11.14 $/h above the polar solution. Those are not local optima. The model, which follows PowerModels 0.21.7,
bounds the branch current too tightly when the tap ratio is below 1, and cuts off the better solution. With corrected limits the difference is gone. A fix is proposed in [PowerModels.jl PR 1028](https://github.com/lanl-ansi/PowerModels.jl/pull/1028).
So confirm every solution in an unmodified polar model.

**An incomplete start can jump.** Started from the voltages and generator outputs of a solution of case1803_snem, but with the branch flows left at zero, Ipopt with a small barrier parameter ended at the other solution of the pair, in both directions. With the flows computed from the voltages it stayed. So a
restart test needs all variables.

## Not established

- That any file has only one solution.
- What holds the solutions of case1888_rte and of the GOC networks.
- How the methods compare under equal conditions.

The search code, its logs and the solutions that are not published as points are not in this repository.
