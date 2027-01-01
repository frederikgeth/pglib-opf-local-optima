# case9241_pegase: seven switches, all 128 combinations

This instance has seven two-way switches, and **every one of their 128 combinations is a solution**. Nine are published here; the other 119 can be rebuilt with one
command. How a switch is defined, tested and explained in general is in [switches.md](switches.md); this page has the details for this instance.

**Credit.** Francois Pacaud described the first four levels besides A on 17 Dec 2026, found with Ipopt from flat starts. They saw that one costs exactly as much as two others
together, and concluded that the points are combinations of independent reactive switches, so that k switches give up to 2^k points. This page confirms that, with k = 7.
In their list the levels are called A1 to A4; here they are A1, A5, A6 and A8.

## The switches

Ten branches with a negative series resistance each connect one generator to the network. At seven of them the reactive output takes one of two well separated values.
`julia --project=. resistance_test.jl case9241_pegase list` prints them (saved in `results/case9241_pegase/resistance_list.txt`).

| Branch | r (pu) | Generator at bus | Low (Mvar) | High (Mvar) | Low costs more by ($/h), all others as in A | Point |
|---|---:|---:|---:|---:|---:|---|
| 15303 | -0.0027 | 2956 | -73 | 172 | 4.22 | A1 |
| 15302 | -0.0027 | 6129 | -72 | 174 | 5.37 | A2 |
| 15304 | -0.0030 | 6874 | -73 | 172 | 9.46 | A3 |
| 15305 | -0.0039 | 5398 | -68 | 177 | 14.88 | A4 |
| 15306 | -0.0040 | 6249 | -68 | 177 | 15.38 | A5 |
| 15315 | -0.0039 | 4994 | -72 | 174 | 24.46 | A7 |
| 15309 | -0.0001 | 9167 | -28 | 23 | -0.01 | not published |

Low and high are the generator's reactive limits, except the high value of 15309, which lies inside its range (-28 to 83 Mvar).

- **Six switches matter, one hardly does.** In A the first six are high and 15309 is low. With 15309 high the cost is 0.01 to 0.03 $/h higher, in every combination of the others.
- **Switches that share a bus interact; the others add up.** 15302, 15303 and 15304 meet at bus 7922, and 15305 and 15306 at bus 7197:

| Low | Sum of the separate costs ($/h) | Actual ($/h) |
|---|---:|---:|
| 15302, 15303 | 9.59 | 12.32 |
| 15302, 15304 | 14.83 | 10.27 |
| 15303, 15304 | 13.68 | 16.27 |
| 15302, 15303, 15304 (A6) | 19.05 | 22.59 |
| 15305, 15306 | 30.26 | 37.48 |

- With one cost for each state of {15302, 15303, 15304}, {15305, 15306}, 15309 and 15315, each of the 128 costs is predicted from the other 127 to within 0.02 $/h, out of a range of
  84.56 $/h. One cost per switch, without the interactions, misses by up to 5.3 $/h.
- **A is the cheapest of the 128**, and it is the point at PGLib's reported objective. This compares the combinations of the known switches. It is not a proof that A is the global
  optimum.
- **The other three branches have one state.** Starting from A, we forced the generators behind 15312, 15346 and 15347 to the other side, one at a time, in three ways each. All nine runs
  went back to A after release.
- `states.jl` does not show all this from the nine points. It finds the six switches, splits off a generator at bus 1822 that follows 15305 and 15306, and says that the costs are not determined.

**The negative resistance holds them.** Re-solving from all nine published points:

| Change | Different solutions reached |
|---|---:|
| none | 9 |
| r = 0 on the 65 other branches with r < 0 | 9 |
| r = 0 on the 10 branches that connect generators | **1** |
| r = 0 on all 75 | 1 |

The starts are known points, so this does not show that the changed problem has one optimum.

## All 128 combinations

`results/case9241_pegase/levels.tsv` lists them: cost, which switches are high, the cost predicted from the others, whether the search had reached it, and the name if
published. The search reached 47. The other 81 were built by setting the switches: confine each generator to a small part of its range on the wanted side, solve, release, solve again.
All started from A. 127 held at the first attempt and one (15303 and 15305 high, the others low) needed another barrier parameter. At the 47 the search knew, it gave the same points, to 3e-6 pu in every voltage.

To build any of them with Ipopt alone, name the switches to change (one to a few minutes each):

```bash
julia --project=. set_switches.jl case9241_pegase A 15303=low 15315=low out.m.gz
```

We publish A, one point for each switch that matters (A1 to A5 and A7), and the two other levels that Francois Pacaud found (A6 and A8). **Cost does not identify these solutions.** Without
15309 there are 64, and 23 neighbours in the list are within 1e-7 (relative) of each other. Compare the switches.

## Checks

All nine points pass checks 1 to 3, with a largest violation of 5.8e-11. The second-order necessary condition holds, the sufficient condition is not established.
After crossover LICQ holds with no negative and nine flat eigenvalues. MadNLP, started at each point with a barrier parameter of 1e-6 and of 1e-4, returns to it. Under Ipopt's default options A stays, A7 goes to A1, and all
others go to A, so a default solve can miss them all.

**The 119 others were checked less.** Each was solved with Ipopt, with the polish options or `tol` 1e-8, and no bound relaxation. `crossover.jl`, with `mult_tol` 1e-10 only, finds the same for every one of the 128: LICQ holds, no negative and nine flat eigenvalues.
For nine of them the polish before that step ended at Ipopt's acceptable tolerance or failed once and was repeated with `tol` 1e-8. They did not go through `verify.jl` and `second_order.jl`.

**Barriers.** Cost profiles between two solutions that differ in one switch: its reactive output is moved in ten steps and everything else is re-optimized, from both ends. The climb is
above the dearer end. All fourteen profiles connect, in both directions. A climb is measured along one path, so another path may climb less, and between the steps the cost was
not looked at.

| Switch (branch) | Climb, others as in A ($/h) | Climb, all others low ($/h) |
|---|---:|---:|
| 15302 | 6.2 | 3.3 |
| 15303 | 7.7 | 4.4 |
| 15304 | 6.8 | 3.8 |
| 15305 | 8.5 | 6.8 |
| 15306 | 8.8 | 6.9 |
| 15309 | 0.011 | 0.019 |
| 15315 | 5.4 | 5.4 |

**15309 is shallow**: its climb is 2e-9 of the cost. That is why none of the points with it high is published. Whether those 64 count as solutions of their own is open to discussion;
without them there are 64.

## How the points were found

With POUNCE v0.24.1 on the polar model, without bound relaxation, and re-solved with Ipopt. The `provenance` field of each `.json.gz` file has the start, the parents,
the random seed and the options.

| Point | Found by |
|---|---|
| A, A1, A5 | flat start with all loads changed at random, then the true loads |
| A8 | flat start with an initial barrier parameter of 1e-3 |
| A2, A4, A6, A7 | start from a known solution, with the surroundings of one bus copied in from another |
| A3 | a combination predicted before it was solved: 6,243,101.39 predicted, 6,243,101.47 found |

A1, A5, A6 and A8 are levels that Francois Pacaud had found before. For A5, A6 and A8 the same generators switch. Their A1 was not analysed, so we match it by cost
only (+4.2 $/h). The last step of every recipe was run again and gave the same cost. The search code is not in this repository.

`set_switches.jl`, started from A, gives all eight other points, to 3e-7 pu in every voltage. The commands are in the `provenance` fields.

## Not established

- That any of these points is a strict or global minimum.
- That there are no other solutions, for instance with a different active dispatch. What is complete is the list of combinations of these seven switches.
- Where the negative resistances come from. They are typical of the star equivalent of a three-winding transformer. If they are an artefact of that conversion,
  so are these optima; they are optima of the PGLib file as published.
