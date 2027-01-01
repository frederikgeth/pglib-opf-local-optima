# case13659_pegase__api: 31 solutions from eight switches

We know 31 different solutions of this instance, 14 of them published here. They are combinations of eight two-way switches. How a switch is
defined, tested and explained in general is in [switches.md](switches.md); this page has the details for this instance.

## The switches

Thirteen branches with a negative series resistance each connect one generator, or one plant, to the network. At eight of them the plant's total
reactive output takes one of two well separated values, in all 31 solutions, and nothing in between. At the other five it is the same in all of them.
`julia --project=. resistance_test.jl case13659_pegase__api list` prints the outputs (saved in `results/case13659_pegase__api/resistance_list.txt`).

| Branch | r (pu) | Generators at buses | Low (Mvar) | High (Mvar) | Low to high costs ($/h) | Between |
|---|---:|---|---:|---:|---:|---|
| 13799 | -0.0273 | 10452 | -21 | 1.6 | 2.60 | A, A11 |
| 13800 | -0.0167 | 5116 | -35 | 1.4 | 5.57 | A7, one not published |
| 15363 | -0.0027 | 480-483 | -494 to -488 | 43 | 160.94 | A5, A9 |
| 15364 | -0.0027 | 12137-12140 | -375 to -368 | 100 | 119.39 | Aprime, A |
| 15365 | -0.0030 | 12133-12136 | -475 to -464 | 79 to 83 | 192.18 | Aprime, A12 |
| 15366 | -0.0039 | 5089, 5090, 12131, 12132 | -279 or -251 | 186 or 264 | 26.13 or 149.34 | A4, A6 or A5, A8 |
| 15367 | -0.0040 | 5085, 5086, 5091, 5092 | -326 or -286 | 131 or 215 | 18.30 or 141.50 | A4, A5 or A6, A8 |
| 15376 | -0.0039 | 4053, 4054, 4056, 11345 | -426 | 92 to 93 | 129.06 to 130.30 | A4, A7 to A8, A1 |

- **The costs add up, with one exception.** Branches 15366 and 15367 meet at bus 10548. Switching both to high costs 123 $/h more than the two
  separately. That is why the table has two values for them. All eight combinations of these two and 15376 were found.
- **`states.jl` does not show this from the published points alone.** It works with the limits of single generators and with additive costs. From the 14 points it
  reports nine groups and that the costs are not determined. Given 29 of the solutions, it merged 15366, 15367 and 15376 into one switch with eight states.
- With one cost per switch and an extra term for each pair of 15366, 15367 and 15376, every solution is predicted from the others to
  within 0.26 $/h (median 0.03), out of a range of 490 $/h.
- **In A4 all eight switches are low.** Every flip from there costs something in this fit, so it ranks A4 first among the 256 combinations. This is a
  statement about the eight known switches, not a proof that A4 is the global optimum.
- PGLib's reported objective matches A, in which 15364, 15367 and 15376 are high.

**The negative resistance holds them.** Re-solving from all 14 published points:

| Change | Different solutions reached |
|---|---:|
| none | 14 |
| r = 0 on the 65 other branches with r < 0 | 14 |
| r = 0 on the 13 branches that connect generators | **1** |
| r = 0 on all 78 | 1 |

The starts are known points, so this does not show that the changed problem has one optimum.

## All solutions found

`results/case13659_pegase__api/levels.tsv` lists the 31 solutions: cost, which switches are high, the cost predicted from the other 30, and the name if published. We
publish the four points that were here, A3, the cheapest, and one point for each state in that eight-state description (A4 to A12). The other 17 were found and
re-solved with Ipopt but are not in `points/`.

31 of 256 combinations is a small part. **Most of the others were not tried, and we do not know how many of them exist.** The remaining five branches
(13803, 15370, 15373, 15407, 15408) may have a second state that no search has reached.

## Checks

All nine new points pass checks 1 to 3. The second-order necessary condition holds, the sufficient condition is not established (as at the other points
of this instance). After crossover LICQ holds with no negative and 169 or 172 flat eigenvalues. MadNLP, started at each point with a barrier parameter of 1e-6
and of 1e-4, returns to it with a cost within 0.001 $/h. Under Ipopt's default options all but A9 go to A or Aprime, so a default solve can miss them all.

**Barriers.** Cost profiles between two solutions that differ in one switch: one voltage or output is moved in ten steps and everything else is
re-optimized, from both ends. The climb is above the dearer end. It is measured along one path, so another path may climb less, and between the steps the cost was not
looked at.

| Switch (branch) | Climb ($/h) | Measured between |
|---|---:|---|
| 13799 | 0.064 | A-A11 |
| 13800 | 0.044 | A7 and the level at 9,385,697.94 |
| 15363 | 2.9 | A5-A9 |
| 15364 | 1.8 | Aprime-A |
| 15365 | 3.1; 3.1 | Aprime-A12; A7 and the level at 9,385,884.54 |
| 15366 | 10.2; 10.3 | Aprime-A1; A5-A8 |
| 15367 | 58.4; 53.8 | Aprime-A7; A4-A5 |
| 15376 | 23.0; 23.0; 22.9 | Aprime-A5; A3-A6; A1-A8 |

Where two or three pairs were measured, a switch climbs nearly the same amount whatever the other switches are. Mostly only one of the two directions connected; the other ended in a
different solution. For A4-A6 and A4-A7 none did, so A4 has a measured climb only towards A5.

**A11 is shallow**: 0.064 $/h (7e-9 relative) above A11 the path falls to A. It is published because it is the only point here with 13799 high. Whether it should count
as a solution of its own is open to discussion. Switch 13800 is as shallow where we measured it (0.044 $/h), and only A10 has it high.

## How the points were found

All were found with POUNCE v0.24.1 on the polar model, without bound relaxation, and re-solved with Ipopt. The `provenance` field of each
`.json.gz` file has the start, the parents, the random seed and the options.

| Point | Found by |
|---|---|
| A9 | flat start, with the solver's problem scaling switched off |
| A12 | start from point A of case13659_pegase |
| A7 | start from A, with the surroundings of bus 5085 copied in from A3 |
| A5 | from A9: two generators forced to the far end of their reactive range, solved, released |
| A8, A6, A4 | start from A9, A5 and A6, with the surroundings of one bus copied in from another solution |
| A10, A11 | combinations predicted before they were solved: 9,385,817.73 and 9,385,833.41 predicted, 9,385,817.33 and 9,385,833.44 found |

The order matters: A4, the cheapest, was the last level the search found, and needed A9, A5, A6 and A12 first. The last step of every recipe was run again and
gave the same cost. The chains back to a flat start were not run again as a whole. The search code is not in this repository.

**Rebuild a point with Ipopt alone.** From Aprime (A for A10 and A11), hold the bus voltages below within 0.001 pu, solve, release them, and solve again with the
polish options of `src/common.jl`. This gave all nine points, to 1e-8 in cost and 1e-5 pu in every voltage. The first solve used `mu_init` 1e-2, but 1e-6 for A10,
A11 and A12, where 1e-2 ended in another solution. The voltages were read from the points, so this is a way to check them, not to find them.

| Point | From | Voltages held (pu) |
|---|---|---|
| A4 | Aprime | 4056: 0.913, 5086: 0.945, 5089: 0.929, 5090: 0.924, 5091: 0.948, 5092: 0.9, 11345: 0.94, 12132: 0.909 |
| A5 | Aprime | 4056: 0.913, 11345: 0.94 |
| A6 | Aprime | 4056: 0.913, 5086: 0.971, 5089: 1.098, 5090: 1.097, 5091: 0.973, 5092: 0.913, 11345: 0.94, 12132: 1.1 |
| A7 | Aprime | 4056: 1.1, 5086: 0.945, 5089: 0.929, 5090: 0.924, 5091: 0.948, 5092: 0.9, 11345: 1.1, 12132: 0.909 |
| A8 | Aprime | 4056: 0.913, 5086: 1.1, 5089: 1.1, 5090: 1.1, 5091: 1.1, 5092: 1.1, 11345: 0.94, 12132: 1.1 |
| A9 | Aprime | 480: 1.1, 481: 1.1, 482: 1.1, 4056: 0.913, 11345: 0.94 |
| A10 | A | 4056: 1.1, 5086: 0.945, 5089: 0.929, 5090: 0.924, 5091: 0.948, 5092: 0.9, 5116: 1.1, 11345: 1.1, 12132: 0.909 |
| A11 | A | 10452: 1.1 |
| A12 | Aprime | 12133: 1.1, 12135: 1.1 |

## Not established

- That any of these points is a strict or global minimum.
- That the list of switches, or of combinations, is complete.
- Why some starts reach a combination and others do not. Six of ten combinations predicted for this instance were not reached. Those six included a voltage
  that we had wrongly counted as a switch; all their other switches were as predicted.
- Where the negative resistances come from. They are typical of the star equivalent of a three-winding transformer. If they are an artefact of that conversion,
  so are these optima; they are optima of the PGLib file as published.
