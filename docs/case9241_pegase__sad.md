# case9241_pegase__sad: seven switches, all 128 combinations

This is the small-angle-difference variant of [case9241_pegase](case9241_pegase.md). It also has seven two-way switches, and again **every one of their 128 combinations is a solution**. Eight are
published here; any combination can be rebuilt with one command. How a switch is defined, tested and explained in general is in [switches.md](switches.md).

Six switches are the same as on case9241_pegase. The seventh is different: two generators that change together.

## The switches

`julia --project=. resistance_test.jl case9241_pegase__sad list` prints the reactive outputs (saved in `results/case9241_pegase__sad/resistance_list.txt`).

| Branch | r (pu) | Generator at bus | Low (Mvar) | High (Mvar) | Low costs more by ($/h), all others as in A | Same on case9241_pegase | Point |
|---|---:|---:|---:|---:|---:|---:|---|
| 15303 | -0.0027 | 2956 | -73 | 172 | 4.34 | 4.22 | A1 |
| 15302 | -0.0027 | 6129 | -72 | 174 | 5.54 | 5.37 | A4 |
| 15304 | -0.0030 | 6874 | -73 | 172 | 9.82 | 9.46 | A5 |
| 15305 | -0.0039 | 5398 | -68 | 177 | 17.89 | 14.88 | A6 |
| 15306 | -0.0040 | 6249 | -68 | 177 | 18.42 | 15.38 | A7 |
| 15315 | -0.0039 | 4994 | -72 | 174 | 22.12 | 24.46 | A2, together with the next one |
| 15346 and 15347 | -0.0004 | 3284 and 5059 | -29 and 82 (as in A) | 82 and -29 | reversed from A: 0.022 | no second state found | A2 |

Low and high are the generators' reactive limits.

- **The pair.** Branches 15346 and 15347 lead to the same bus, 376. One of the two generators is at its upper limit and the other at its lower limit, in all 128 solutions. Forcing both to the same side,
  in two different settings of the other switches, always ended with one of them back on the other side. Which of the two is high changes the cost by 0.022 $/h.
- **Switches that share a bus interact; the others add up.** 15302, 15303 and 15304 meet at bus 7922, and 15305 and 15306 at bus 7197:

| Low | Sum of the separate costs ($/h) | Actual ($/h) |
|---|---:|---:|
| 15302, 15303 | 9.88 | 12.79 |
| 15302, 15304 | 15.36 | 10.35 |
| 15303, 15304 | 14.16 | 16.91 |
| 15302, 15303, 15304 (A3) | 19.70 | 23.09 |
| 15305, 15306 | 36.31 | 42.73 |

- With one cost for each state of {15302, 15303, 15304}, {15305, 15306}, 15315 and the pair, each of the 128 costs is predicted from the other 127 to within 0.02 $/h, out of a range of
  87.92 $/h. One cost per switch, without the interactions, misses by up to 5.3 $/h.
- **A is the cheapest of the 128**, and it is the point at PGLib's reported objective. This compares the combinations of the known switches. It is not a proof that A is the global
  optimum.
- **The other two candidate branches have one state.** Starting from A, we forced the generators behind 15309 and 15312 to the other side, in three ways each. All six runs went back to A after
  release. On case9241_pegase, 15309 does switch.
- `states.jl` cannot separate 15315 from the pair, because only A2 changes either of them among the eight points. It also splits off a generator at bus 1822 that follows 15305 and 15306, and says that the
  costs are not determined.

**The negative resistance holds them.** Re-solving from all eight published points:

| Change | Different solutions reached |
|---|---:|
| none | 8 |
| r = 0 on the 65 other branches with r < 0 | 8 |
| r = 0 on the 10 branches that connect generators | **1** |
| r = 0 on all 75 | 1 |

The starts are known points, so this does not show that the changed problem has one optimum.

## All 128 combinations

`results/case9241_pegase__sad/levels.tsv` lists them: cost, which switches are high, the cost predicted from the others, whether an earlier search had reached it, and the name if
published. 67 were known before, from our search and from the points already here. The other 61 were built by setting the switches directly from A. All 128 held at the first attempt, and the 67 came out
the same, to 3e-6 pu in every voltage.

To build any of them with Ipopt alone, name the switches to change (one to a few minutes each):

```bash
julia --project=. set_switches.jl case9241_pegase__sad A 15303=low 15315=low out.m.gz
julia --project=. set_switches.jl case9241_pegase__sad A 15346=high 15347=low          # the pair
```

A to A3 were already here. A4 to A7 are new, one for each switch that had no point of its own. **Cost does not identify these solutions.** With the pair as in A there are 64, and 31 neighbours in the list are
within 1e-7 (relative) of each other. Compare the switches.

## Checks

All eight points pass checks 1 to 3, with a largest violation of 3.0e-11. The second-order necessary condition holds, the sufficient condition is not established. After crossover (`mult_tol` 1e-10) LICQ
holds with no negative and four flat eigenvalues. MadNLP, started at each new point with a barrier parameter of 1e-6 and of 1e-4, returns to it. Under Ipopt's default options A stays and all others go to
A, so a default solve can miss them all.

**The combinations without a name were checked less.** Each was solved with Ipopt's polish options and no bound relaxation, and `crossover.jl` with `mult_tol` 1e-10 finds the same for every one of the 128: LICQ holds, no
negative and four flat eigenvalues. They did not go through `verify.jl` and `second_order.jl`.

**Barriers.** Cost profiles between two solutions that differ in one switch: its reactive output is moved in ten steps and everything else is re-optimized, from both ends. The climb is
above the dearer end. All fourteen profiles connect, in both directions. A climb is measured along one path, so another path may climb less, and between the steps the cost was not looked at.

| Switch (branch) | Climb, others as in A ($/h) | Climb, all others low ($/h) |
|---|---:|---:|
| 15302 | 6.4 | 3.5 |
| 15303 | 8.1 | 4.6 |
| 15304 | 7.1 | 4.0 |
| 15305 | 8.6 | 6.7 |
| 15306 | 8.7 | 6.9 |
| 15315 | 5.3 | 5.3 |
| 15346 and 15347 | 0.30 | 0.46 |

## How the points were found

A to A3: see the `source` field of their files. A4 to A7 were found with POUNCE v0.24.1 on the polar model, without bound relaxation, and re-solved with Ipopt. Their `.json.gz` files have a `provenance` field
with the start, the parents, the random seed and the options.

| Point | Found by |
|---|---|
| A6, A7 | flat start with all loads changed at random, then the true loads |
| A4, A5 | start from a known solution, with the surroundings of one bus copied in from another |

The last step of every recipe was run again and gave the same cost. The search code is not in this repository. `set_switches.jl`, started from A, gives all seven other points, to about 3e-7 pu in every voltage.

## Not established

- That any of these points is a strict or global minimum.
- That there are no other solutions, for instance with a different active dispatch. What is complete is the list of combinations of these seven switches.
- Why the pair switches here and not on case9241_pegase, and why 15309 does the opposite.
- Where the negative resistances come from. They are typical of the star equivalent of a three-winding transformer. If they are an artefact of that conversion,
  so are these optima; they are optima of the PGLib file as published.
