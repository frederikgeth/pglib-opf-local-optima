# Levels are combinations of switches

On the large PEGASE instances the known local optima are not independent of each other. They are combinations of a few local *switches*: groups
of reactive limits (and sometimes a branch limit) that hold in one of a few ways, largely independently of the rest of the network. The costs of the
switches add up. This page says how we establish that, how far it was tested, what holds the switches, and what is not known.

The idea is Francois Pacaud's. On 17 Dec 2026 they described four levels of case9241_pegase besides A, found that one costs exactly as much as two others
together, and concluded that such points are combinations of independent two-way switches of reactive output, so that k switches can give 2^k points.

## In four published points

`states.jl` lists which limits differ between points and groups them. For four points of case13659_pegase__api:

| Point | Generators at 5089, 5090, 12132 | Generators at 12137, 12138, 12139 | Cost above Aprime ($/h) |
|---|---|---|---:|
| Aprime | lower limit | lower limit | 0 |
| A | lower limit | off the limit | 119.386 |
| A1 | off the limit | lower limit | 149.792 |
| A2 | off the limit | off the limit | 269.178 |

119.386 + 149.792 = 269.178. The four points are two switches with two states each.

A script that is given few points can only group what it sees. On case1888_rte, with six points, `states.jl` reports that the points do not determine
the costs. More points can also show more. The 14 published points of case13659_pegase__api differ in more limits than the four above, too many for 14 points to
determine the costs, and the script says so (output: `results/case13659_pegase__api/states.txt`). With all 31 known solutions the picture is clear: eight
two-way switches, one per branch with a negative resistance. [case13659_pegase__api.md](case13659_pegase__api.md) works that instance out.

## Eight instances in full

On case9241_pegase there are seven such switches, and we set every combination directly. **All 128 are solutions**: each holds its switches after release and is stationary at
Ipopt's polish options. The costs follow from the switch states to within 0.02 $/h, if switches whose branches share a bus are taken together. So there the count of 2^k points that
Francois Pacaud proposed is exact. [case9241_pegase.md](case9241_pegase.md) has the details. The same holds on [case9241_pegase__sad](case9241_pegase__sad.md): seven switches, 128 combinations, all
solutions. There one switch is two generators on one bus that are always at opposite limits, so a switch is not always one branch.

[case8387_pegase](case8387_pegase.md) and its `__api` and `__sad` variants have seven switches each too, and again all 128 combinations of each are solutions. That makes 640 combinations on five instances, without one that
fails. There some values lie inside the reactive range, and the costs follow from the states to within 0.12 $/h. `set_switches.jl` sets combinations. It is made for
single generators with values at their limits, as here. In one trial on case13659_pegase__api, whose plants have values inside their range, it reached the right point (A5) but
hit its iteration limit on the way and did not recognise the point.

On [case13659_pegase and case13659_pegase__sad](case13659_pegase.md) every combination holds as well, 16 and 32, but not every switch has two states: two branches that share a bus have four states together. Our search had found
12 solutions on each, and every combination of the states it knew was among them. Setting each branch directly then gave three more states. So a complete list of combinations does not show that the list of states is complete.

On [case9241_pegase__api](case9241_pegase__api.md) seven two-way switches and a group of three generators with three states give 384 combinations, all solutions. Aprime, the cheapest, is 46.92 $/h below the level that PGLib reports. Here too the search had missed a state:
it needs two generators on one bus to move together.

## Does it predict?

We searched nine instances (the base, `__api` and `__sad` variants of case8387_pegase, case9241_pegase and case13659_pegase) and fitted one
cost per switch state. From the fit we drew 77 combinations that no point had, at random, and fixed their predicted costs, the tolerance and the
scoring rule before solving any of them.

| Instance | Reached the predicted states | Cost within tolerance | Median error ($/h) | Largest error | Tolerance |
|---|---:|---:|---:|---:|---:|
| case8387_pegase | 10 of 10 | 10 | 0.04 | 0.12 | 0.12 |
| case8387_pegase__api | 10 of 10 | 10 | 0.02 | 0.09 | 0.52 |
| case8387_pegase__sad | 10 of 10 | 10 | 0.03 | 0.08 | 0.10 |
| case9241_pegase | 10 of 10 | 10 | 0.15 | 0.26 | 0.52 |
| case9241_pegase__api | 9 of 10 | 6 | 0.21 | 0.58 | 0.37 |
| case9241_pegase__sad | 10 of 10 | 10 | 0.10 | 0.18 | 0.53 |
| case13659_pegase | 4 of 4 | 4 | 0.03 | 0.05 | 0.06 |
| case13659_pegase__api | 4 of 10 | 4 | 0.12 | 0.40 | 0.75 |
| case13659_pegase__sad | 0 of 3 | 0 | | | 0.04 |
| **All** | **67 of 77** | **64** | **0.06** | **0.58** | |

All rows are in `results/switches/prediction.tsv`. The ten that did not reach their states, as far as we understand them *after* seeing the score:

- case13659_pegase__sad (3): the procedure could not set one of the switches, not even in combinations known to exist. Started from a point that already
  has that state, all three formed, with errors up to 0.04 $/h.
- case13659_pegase__api (6): we had counted one drifting voltage as a switch. The six agree in every other switch.
- case9241_pegase__api (1): the combination exists. Set directly later, it costs 7,068,857.23, 0.27 $/h below the prediction. Why the procedure did not reach it is not explained.

The test used an earlier description, in which a state was a voltage pattern found with a fixed threshold. That caused the second item, and `states.jl` now
uses limits instead. With limits, a fit that was frozen beforehand predicted 78 further solutions with a largest error of 0.07 $/h. Another 18
solutions had a state that the fit had not seen. **The lists of states are therefore not known to be complete.**

These combinations were re-solved with Ipopt from the point found, but were not put through checks 1 to 4. The points themselves are not in this
repository yet; a selection will be proposed instance by instance.

## Consequences

- **Cost does not identify a solution.** 36 of the 67 combinations reached lie within 1e-7 (relative) of a level we already had, with other switches set.
  Compare states, not only objectives. This is why "stays" in check 3 is now 1e-8, with everything up to 1e-7 marked as drift.
- **The number of levels says little.** A few switches give many combinations. New information is a new switch or a new state.

## What holds the switches

PEGASE instances contain branches with a small *negative* series resistance (78 on case13659_pegase__api, from -1e-4 to -3e-2 pu). Such values are
typical of the star equivalent of a three-winding transformer; we have not traced where these come from. In such a branch the active loss r·|I|² is negative:
more current gives more active power. A generator, or a plant, that is connected through one such branch alone gains from reactive flow in either
direction, so both of its reactive limits can be a local optimum.

`resistance_test.jl` sets r = 0 on chosen branches and re-solves from every point, with PowerModels and Ipopt. If the negative resistance holds the switches, the points should
collapse when it is removed at the generators, and should not when it is removed elsewhere:

| Instance | Starting points | Nothing changed | r = 0 elsewhere (control) | r = 0 at the generators | r = 0 on all |
|---|---:|---:|---:|---:|---:|
| case13659_pegase__api, the 14 published points | 14 | 14 solutions | 14 (65 branches) | **1** (13 branches) | 1 (78) |
| case8387_pegase, the cheapest solution and its seven neighbours | 8 | 8 | 8 (65) | **1** (10) | 1 (75) |
| case8387_pegase__sad, the cheapest solution and its seven neighbours | 8 | 8 | 8 (65) | **1** (10) | 1 (75) |
| case8387_pegase__api, the cheapest solution and its seven neighbours | 8 | 8 | 8 (65) | **1** (10) | 1 (75) |
| case9241_pegase, the nine published points | 9 | 9 | 9 (65) | **1** (10) | 1 (75) |
| case9241_pegase__sad, the eight published points | 8 | 8 | 8 (65) | **1** (10) | 1 (75) |
| case9241_pegase__api, the ten published points | 10 | 10 | 10 (65) | **1** (10) | 1 (75) |
| case13659_pegase, the six published points | 6 | 5 * | 5 * (65) | **1** (13) | 1 (78) |
| case13659_pegase__sad, the eight published points | 8 | 7 * | 7 * (65) | **2** (13) | 2 (78) |

\* One switch has a barrier of only 0.06 $/h, and the re-solve leaves it by itself. With `--tight` it stays, and is lost only with r = 0 at the generators (`resistance_tight_*.txt`).

The outputs are `results/<instance>/resistance_*.txt`. The same test in our search code:

| Instance | Starting points | Nothing changed | r = 0 elsewhere | r = 0 at the generators | r = 0 on all |
|---|---:|---:|---:|---:|---:|
| case8387_pegase | 8 | 8 solutions | 8 (65) | **1** (10) | not run |
| case9241_pegase | 8 | 8 | 8 (65) | **1** (10) | not run |
| case13659_pegase__api | 6 | 6 | not run | **1** (13) | 1 (78) |
| case13659_pegase__sad | 6 | 5 | not run | **2** (13) | 2 (78) |

What this does not show:

- The starts are known points. Ending together does not prove that the changed problem has one optimum.
- The instances from other sources (RTE, EPIGRIDS, GOC) were not tested.
- On case13659_pegase__sad two solutions remain, 49 $/h apart, when all negative resistances are zero. There two generators exchange active power (1,105 and 500 MW,
  or 500 and 1,059 MW). So negative resistance is not the only cause. [case13659_pegase.md](case13659_pegase.md#a-switch-without-negative-resistance) gives the likely one, a surplus of reactive power.
- We have not searched the literature for earlier descriptions of this effect.
