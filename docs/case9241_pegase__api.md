# case9241_pegase__api: 384 solutions, 96 of them cheaper than the reported one

This is the heavily loaded variant of [case9241_pegase](case9241_pegase.md). It has seven two-way switches and one group of three generators with three states, and **every one of the 2^7 x 3 = 384 combinations is a solution**.
PGLib's reported cost, 7.0679e+06, fits A, which Ipopt reaches from a flat start. **Aprime is 46.92 $/h cheaper**, and 96 of the 384 cost less than A. Ten points are published here; any other can be rebuilt with one command.
How a switch is defined, tested and explained in general is in [switches.md](switches.md). The idea that the levels are combinations of independent switches is Francois Pacaud's.

## The switches

Ten branches with a negative series resistance each connect one generator to the network. `julia --project=. resistance_test.jl case9241_pegase__api list` prints the reactive outputs behind them (saved in
`results/case9241_pegase__api/resistance_list.txt`). The costs and barriers are for changing one switch of Aprime:

| Branch | r (pu) | Generator at bus | In Aprime (Mvar) | Changed (Mvar) | Cost ($/h) | Barrier ($/h) | Point |
|---|---:|---:|---:|---:|---:|---:|---|
| 15309 and 15312 | -0.0001 | 9167 and 4398 | 83 and -50 | -39 and 94 | 0.003 | 0.26 | **A1** |
| 15309 | -0.0001 | 9167 | 83 | -19 | 0.204 | 0.010 | not published |
| 15346 and 15347 | -0.0004 | 3284 and 5059 | 176 and -34 | -14 and 160 | 0.439 | 1.27 | **A2** |
| 15304 | -0.0030 | 6874 | 203 | -203 | 9.21 | 31.8 | **A3** |
| 15315 | -0.0039 | 4994 | 174 | -142 | 9.37 | 22.3 | **A4** |
| 15303 | -0.0027 | 2956 | 173 | -143 | 11.69 | 14.1 | **A5** |
| 15305 | -0.0039 | 5398 | 177 | -131 | 18.09 | 18.2 | **A6** |
| 15306 | -0.0040 | 6249 | -269 | 269 | 44.67 | 62.3 | **A7** |
| 15302 | -0.0027 | 6129 | -1,326 | 1,326 | 996.35 | 792 | **A8** |

A is Aprime with two switches changed, 15305 and 15306.

- **Three generators around bus 7359 form one group.** 15309 and 15312 meet there, and a third generator sits at the bus itself. Its output is -46 Mvar in Aprime, -53 (its lower limit) in A1 and 53 (its upper limit) in the unpublished state.
- **The pair 15346 and 15347** has one generator at its upper limit and the other inside its range. Forced both high, or both low, it returned to one of these two states.
- **Switches that share a bus interact; the others add up.** With one cost for each state of {15302, 15303, 15304} (bus 7922), {15305, 15306} (bus 7197), 15315, the pair and the group at 7359, each of the 384 costs is predicted from the
  other 383 to within 0.05 $/h, out of a range of 1,053 $/h. With one cost per switch it misses by up to 36 $/h.
- **Aprime is the cheapest of the 384.** This compares the combinations of the known states. It is not a proof that Aprime is the global optimum.
- **Our search had missed a state.** It had met 15312 in one state only, in all 81 solutions known before. Pushing each generator through its range then gave A1, and with it 128 more solutions. Generators that share a bus have to be moved
  together. We moved the same three together on case9241_pegase and `__sad`, in nine ways each from A, and found nothing beyond the switches on those pages.
- **A marginal fourth state of the group**, with -39, -33 and 53 Mvar, costs 0.22 $/h more than Aprime. On the way to the unpublished state above, the cost climbs 0.0003 $/h and then falls, and the crossover cannot decide whether it is a minimum.
  We do not count it.

**The negative resistance holds them.** Re-solving from the ten published points:

| Change | Different solutions reached |
|---|---:|
| none | 10 |
| r = 0 on the 65 other branches with r < 0 | 10 |
| r = 0 on the 10 branches that connect generators | **1** |
| r = 0 on all 75 | 1 |

The starts are known points, so this does not show that the changed problem has one optimum.

## All 384 combinations

`results/case9241_pegase__api/levels.tsv` lists them: cost, state of each switch, the cost predicted from the others, whether it was known before we set switches directly, and the name if published. `bus_7359` is 1 for the state in Aprime, 2 for A1, 3 for the
unpublished one. 81 were known. The other 303 were built from the nearest known one, by confining the generators to a small part of their range, solving, releasing and solving again. Each reached the combination that was asked for.

```bash
julia --project=. set_switches.jl case9241_pegase__api A 15305=high 15306=low                # Aprime
julia --project=. set_switches.jl case9241_pegase__api Aprime 15309=low 15312=high:0.25      # A1
julia --project=. set_switches.jl case9241_pegase__api Aprime 15346=low:0.5 15347=high       # A2
julia --project=. set_switches.jl case9241_pegase__api Aprime 15304=low                      # A3; likewise 15315, 15303, 15305 (A4 to A6)
julia --project=. set_switches.jl case9241_pegase__api Aprime 15306=high                     # A7; likewise 15302 (A8)
julia --project=. set_switches.jl case9241_pegase__api Aprime 15309=low:0.2 15312=low        # the unpublished state
```

These commands were run and give the points to 2e-6 pu in every voltage. For A8 the script also reports that generator 1351 moved by 21 MW. That belongs to the switch: the result is A8.

**Cost does not identify these solutions.** 337 of the 383 neighbours in the list are within 1e-7 (relative) of each other. Aprime and A1 are 3.8e-10 apart, closer than the limit of 1e-8 that `verify.jl` uses for "stays", so for these two look
at the voltages: they differ by 0.008 pu at bus 4398, and the restart moves each by less than 2e-9 pu.

## This instance needs stricter solver settings

Its branches include some of very low impedance. With the polish options used elsewhere in this repository, Ipopt often does not settle at its solutions.

- **Ipopt.** The cause is the accuracy of the linear solver. On four hard solutions, `tol` 1e-8 alone solved one; with stricter pivoting as well, all four. With `mumps_pivtol` 1e-2 (default 1e-6), `mumps_pivtolmax` 0.5 and `tol` 1e-8 all 384 solutions converge. `tol` 1e-9 stalls at about 4e-9. The scripts use these settings for this instance
  only (`polish_options` in `src/common.jl`).
- **Crossover.** `src/certify_kkt.jl` first guesses which limits are active, by comparing distance and multiplier. A voltage 1.3e-5 pu from its limit was guessed active. On such a branch that is 0.035 pu of flow, and the equations contradicted each other.
  The guess can now take the units of each constraint into account. This is an option, used for this instance only.

## Checks

All ten points pass checks 1 to 3, with a largest violation of 9.7e-10. The second-order necessary condition holds, the sufficient condition is not established. After crossover there is no negative curvature, with ten flat directions.
MadNLP, started at each of the ten points with a barrier parameter of 1e-6 and of 1e-4, returns to it every time.

**Ipopt's default options fail from these points.** It ends in an error, or reports an infeasible problem, after 2 to 10 minutes, at all ten. With `mumps_pivtol` 1e-2 and `mumps_pivtolmax` 0.5 as the only change, it converges in about 30 s from each of them. A, Aprime, A3, A4 and A7 stay,
A1, A2, A5 and A6 go to Aprime, and A8 goes to an unnamed solution at 7,068,770.97, which differs from it in the state of 15303. So it is the linear solver that fails, not the points.

**LICQ fails by five rows, for a reason in the data.** Buses 6534, 4014, 5690 and 626 are dead ends, with nothing connected, behind branches without resistance or charging (7281, 956, 11223 and 7166). No current flows, so each has the voltage of its neighbour, and both are
at the same limit: one of the two limits is redundant. The fifth is branch 7063, between buses 3246 and 124. Both voltages are at 1.1 pu and the branch has no charging, so the apparent power is the same at both ends, and both
ends are at the thermal limit. So the multipliers are not unique.

**The solutions without a name were checked less.** Each of the 384 was solved with the settings above and no bound relaxation. The largest violation is 1.0e-9. The crossover finds the same at every one: no negative curvature, no multiplier with the wrong
sign, ten flat directions, five dependent rows. They did not go through `verify.jl` and `second_order.jl`.

**Barriers.** The column above is from cost profiles between Aprime and the changed point: a reactive output is moved in 14 steps and everything else is re-optimized, from both ends. The climb is above the dearer end. Another path may climb less, and
between the steps the cost was not looked at. Both directions agree to 0.02 $/h or better. One of the four profiles to A1, along 15309 from Aprime, ended in the marginal state instead of A1; the other three connect.

## How the points were found

| Point | Found by |
|---|---|
| A | Ipopt with default options from a flat start |
| A4 | POUNCE, flat start with all loads changed at random, then the true loads |
| Aprime, A2, A5, A6, A7 | POUNCE, from a known solution with the surroundings of one bus copied in from another |
| A1 | pushing each generator through its range, from Aprime |
| A3, A8 | setting the switch directly |

The search used POUNCE v0.24.1 without bound relaxation, on the polar model, except for A2 (scaled current-voltage model). Each `.json.gz` file has a `provenance` field with the start, the parents, the random seed and the options. The last step of every recipe was run again
and gave the same cost. The search code is not in this repository.

## Not established

- That any of these points is a strict or global minimum.
- That the list of states is complete. We found one of them only by forcing it.
- Why the pair switches here and on `__sad`, but not on case9241_pegase.
- Where the negative resistances come from. They are typical of the star equivalent of a three-winding transformer. If they are an artefact of that conversion, so are these optima; they are optima of the PGLib file as published.
