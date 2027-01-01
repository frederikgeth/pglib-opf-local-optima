# case8387_pegase, `__sad` and `__api`: seven switches each, all combinations

Each of the three variants has seven two-way switches, and **all 128 combinations of each are solutions**, 384 in total. 22 are published here; any other can be rebuilt with one
command. How a switch is defined, tested and explained in general is in [switches.md](switches.md). The idea that the levels are combinations of independent two-way switches is
Francois Pacaud's.

## The switches

Ten branches with a negative series resistance each connect one generator to the network. `julia --project=. resistance_test.jl case8387_pegase list` prints the reactive outputs behind them (saved
in `results/<instance>/resistance_list.txt`).

**case8387_pegase and case8387_pegase__sad** have the same switches. The costs are for changing one switch of A:

| Branch | r (pu) | Generator at bus | In A (Mvar) | Changed (Mvar) | Cost, base ($/h) | Cost, `__sad` ($/h) | Point |
|---|---:|---:|---:|---:|---:|---:|---|
| 14031 | -0.0039 | 4543 | 174 | -72 | 6.02 | 6.40 | A1 |
| 14018 | -0.0027 | 5561 | 174 | -72 | 7.64 | 7.64 | A2 |
| 14019 | -0.0027 | 2685 | 172 | -73 | 9.98 | 9.98 | **A5** |
| 14020 | -0.0030 | 6236 | 172 | -73 | 11.87 | 11.87 | **A6** |
| 14022 | -0.0040 | 5671 | 177 | -68 | 14.45 | 14.39 | A3 |
| 14021 | -0.0039 | 4902 | 177 | -68 | 17.95 | 17.89 | A4 |
| 14025 and 14028 | -0.0001 | 8318 and 4005 | 83 and -50 | -28 and 57 to 91 | 0.03 | 0.06 | not published |

**case8387_pegase__api** has wider reactive limits and another set of switches. The costs are for changing one switch of Aprime, the cheapest point:

| Branch | Generator at bus | In Aprime (Mvar) | Changed (Mvar) | Cost ($/h) | Point |
|---|---:|---:|---:|---:|---|
| 14062 and 14063 | 2985 and 4602 | -129 and 96 | 129 and -96 | 0.84 | A1 |
| 14018 | 5561 | -112 | 149 | 4.52 | **A4** |
| 14021 | 4902 | -205 | 205 | 7.99 | A2 |
| 14019 | 2685 | 172 | -112 | 8.49 | **A5** |
| 14020 | 6236 | 172 | -115 | 9.37 | **A6** |
| 14031 | 4543 | -258 | 258 | 31.70 | A3, together with the first one |
| 14025 | 8318 | -149 | 149 | 0.03 | not published |

Point A, at PGLib's reported objective, is Aprime with 14021 and 14031 changed: 39.73 $/h more.

- **Most values are reactive limits, some are not.** On `__api` both values of 14018 lie inside the range (-253 to 253 Mvar). On the other two variants, so does the changed value of 14028.
- **Pairs.** Some switches are two generators that change together. 14025 and 14028 meet at bus 6672. 14062 and 14063 on `__api` do not share a bus. Forcing both generators of a pair to the same
  side, in two different settings of the other switches, always ended with one of them back.
- **Branches with one state.** 14062 and 14063 on the base and `__sad`, and 14022 and 14028 on `__api`. We forced each to other values from two settings of the other switches, in up to three ways each. Every
  run that converged went back.
- **Switches that share a bus interact; the others nearly add up.** 14018, 14019 and 14020 meet at bus 7189, and 14021 and 14022 at bus 6526:

| Changed | Base: sum, actual ($/h) | `__sad`: sum, actual | `__api`: sum, actual |
|---|---:|---:|---:|
| 14018, 14019 | 17.62, 19.83 | 17.62, 19.83 | 13.01, 10.17 |
| 14018, 14020 | 19.51, 21.73 | 19.51, 21.73 | 13.89, 11.02 |
| 14019, 14020 | 21.85, 24.08 | 21.85, 24.08 | 17.87, 21.07 |
| 14018, 14019, 14020 | 29.49, 36.16 | 29.49, 36.16 | 22.39, 19.84 |
| 14021, 14022 | 32.40, 39.68 | 32.29, 39.61 | 14022 does not switch |

- On `__api` the interaction is strong enough to change which state is cheaper. Alone, the changed state of 14018 costs 4.52 $/h more. With 14019 and 14020 both changed it costs less, by up to
  1.23 $/h.
- With one cost for each state of {14018, 14019, 14020}, of {14021, 14022} and of every other switch, each cost is predicted from the other 127 to within 0.12 $/h on the base, 0.11 on `__sad`
  and 0.04 on `__api`. The ranges are 81.73, 82.05 and 61.60 $/h. With one cost per switch the errors reach 3.9, 3.9 and 2.4 $/h. Small interactions remain between switches that share no bus, up to
  0.15 $/h (14021 or 14022 with 14031).
- **The cheapest of the 128** is A on the base and `__sad`, and Aprime on `__api`. This compares the combinations of the known switches. It is not a proof that they are global optima.

**The negative resistance holds them.** Re-solving from eight solutions of each variant, namely the cheapest one and the seven that differ from it in one switch:

| Change | Base | `__sad` | `__api` |
|---|---:|---:|---:|
| none | 8 | 8 | 8 |
| r = 0 on the 65 other branches with r < 0 | 8 | 8 | 8 |
| r = 0 on the 10 branches that connect generators | **1** | **1** | **1** |
| r = 0 on all 75 | 1 | 1 | 1 |

The entries are the numbers of different solutions reached. The starts are known points, so this does not show that the changed problem has one optimum.

## All combinations

`results/<instance>/levels.tsv` lists the 128 of each variant: cost, which switches are high, the cost predicted from the others, whether an earlier search or test had reached it, and the name if
published. 58, 49 and 56 were known before; 221 are new. They were built by setting the switches directly: confine each generator to a small part of its range at the wanted value, solve, release, solve
again. All 384 held at the first attempt. Those known before came out the same, to 1e-6 pu in every voltage.

To build one with Ipopt alone, name the switches to change (one to a few minutes each):

```bash
julia --project=. set_switches.jl case8387_pegase A 14019=low 14022=low out.m.gz
julia --project=. set_switches.jl case8387_pegase A 14025=low 14028=high:0.5          # the pair; 14028 ends inside its range
julia --project=. set_switches.jl case8387_pegase__api Aprime 14062=high 14063=low
```

From the cheapest point, `set_switches.jl` gives the other 19 published points and the three unpublished single changes, to 6e-9 pu in every voltage. Where the wanted value is not near a limit it needs a
wider share of the range, as in `14028=high:0.5` above and `14018=high:0.25` on `__api`; with the default it reaches the right solution and reports that it does not hold.

**Cost does not identify these solutions.** Of the 127 neighbours in each list, 76 (base), 78 (`__sad`) and 88 (`__api`) are within 1e-7 (relative) of each other. Compare the switches.

## Checks

All 22 published points pass checks 1 to 3. The largest violation at the seven new ones is 5.4e-10 (A6 of `__sad`; 1.8e-11 at the others). The second-order necessary condition holds, the
sufficient condition is not established. After crossover there is no negative curvature, with four flat directions on the base and `__sad` and ten on `__api`. MadNLP, started at each new point with a barrier
parameter of 1e-6 and of 1e-4, returns to it, to 4.1e-7 pu in every voltage. Under Ipopt's default options A5 and A6 of the base go to A, and A4, A5 and A6 of `__api` to Aprime; A5 and A6 of `__sad` stay.

**The crossover is weaker evidence here than on case9241_pegase.** On the base it keeps five degenerate constraints active whose multiplier has the wrong sign (up to 450), on `__api` two or three (up to 1,200), on
`__sad` none. Its multipliers are then not valid ones. Ipopt's are, and `second_order.jl` uses those and also finds no negative curvature. On `__api` the crossover converges only with `mult_tol` 1e-7. With 1e-8 and
1e-10 it stops at a residual of 1.4e-6.

**LICQ fails by one row at every point, for a reason in the data.** On the base and `__sad`, branches 11042 and 11045 are in series through bus 3397, which has no load and no generator, and both have the rating 57.16 (MVA at
100 MVA base). At that bus their two thermal limits are the same constraint, and it is active. On `__api` that limit is not reached. There bus 5927 has no load or generator and hangs on bus 3835 by one branch without resistance (7281), so the two
voltages are equal, and both are at the limit of 1.1. In both cases the multipliers are not unique. This has nothing to do with the switches.

**The combinations without a name were checked less.** Each was solved with Ipopt's polish options and no bound relaxation, and the crossover finds the same for every one of the 384: LICQ fails by that one row, and there is no negative curvature, with four
flat directions on the base and `__sad` (`mult_tol` 1e-10) and ten on `__api` (1e-7). One base solution needed a second attempt: the re-solve before its crossover failed with a barrier parameter of 1e-6 and converged
with 1e-5 and 1e-7. They did not go through `verify.jl` and `second_order.jl`.

**Barriers.** Cost profiles between two solutions that differ in one switch: its reactive output is moved in ten steps and everything else is re-optimized, from both ends. The climb is
above the dearer end. First value: others as in the cheapest point. Second: all seven switches changed. All 42 profiles connect, 38 of them from both ends. In the other four (three times the pair 14025 and 14028, once 14022) the profile from one end did not arrive, and the climb is that from the other end. A climb is measured along one path, so another path may climb less, and between the steps the cost was not looked at.

| Switch (branch) | Base ($/h) | `__sad` ($/h) | `__api` ($/h) |
|---|---:|---:|---:|
| 14018 | 5.7, 4.1 | 5.7, 4.1 | 8.8, 10.5 |
| 14019 | 4.4, 3.1 | 4.4, 3.1 | 8.6, 8.5 |
| 14020 | 4.8, 3.5 | 4.8, 3.5 | 10.2, 10.1 |
| 14021 | 5.3, 3.8 | 5.3, 3.8 | 35.7, 35.7 |
| 14022 | 6.9, 5.4 | 6.9, 5.4 | no switch |
| 14031 | 4.2, 4.2 | 4.1, 4.1 | 34.8, 34.9 |
| 14025 and 14028 | 0.16, 0.10 | 0.13, 0.08 | 0.58, 0.58 (14025 alone) |
| 14062 and 14063 | no switch | no switch | 1.4, 1.6 |

## How the points were found

The `source` field of the older files says how they were found. The seven new ones (A5 and A6 on the base and `__sad`; A4, A5 and A6 on `__api`) were found with POUNCE v0.24.1 on the polar model, without bound
relaxation, and re-solved with Ipopt. Six came from starting at a known solution with the surroundings of one bus copied in from another. A6 of `__api` was built on purpose: the switch model
had predicted its cost, 5,242,804.57, before it was solved, and it came out at 5,242,804.58. The `provenance` field of each `.json.gz` file has the start, the parents, the random seed and the
options. The last step of every recipe was run again and gave the same cost. The search code is not in this repository.

**Sleiman Mhanna reported the cost of A5 on the base first.** In the review of the seven PEGASE instances (PR 7, 26 Dec 2026), Ipopt's default restart from A ended at 2,771,402.32 on their machine, a cost that
no published point had. Only the cost was reported, so we cannot confirm that it is the same solution as A5. On our machine that restart stays at A.

## Not established

- That any of these points is a strict or global minimum.
- That there are no other solutions, for instance with a different active dispatch. What is complete is the list of combinations of these seven switches.
- Why the set of switches differs between the variants, and why 14062 and 14063 change together on `__api` without sharing a bus.
- Where the negative resistances come from. They are typical of the star equivalent of a three-winding transformer. If they are an artefact of that conversion,
  so are these optima; they are optima of the PGLib file as published.
