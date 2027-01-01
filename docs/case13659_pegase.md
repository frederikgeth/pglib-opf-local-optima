# case13659_pegase and `__sad`: 16 and 32 solutions, and a shallow state that doubles them

These two variants have switches like those of the other PEGASE instances, and **every combination of the states we know is a solution**: 16 on the base and 32 on `__sad`. One more state,
at branch 13803, holds in all of them too, but its barrier is so small that we count it separately. 14 points are published here; any other can be rebuilt with one or two commands. How a switch is
defined, tested and explained in general is in [switches.md](switches.md). The idea that the levels are combinations of independent switches is Francois Pacaud's. The third variant has its
[own page](case13659_pegase__api.md).

## The switches

Thirteen branches with a negative series resistance each connect one generator, or one plant of several, to the network. `julia --project=. resistance_test.jl case13659_pegase list` prints the reactive outputs
behind them (saved in `results/<instance>/resistance_list.txt`). The costs are for changing one switch of A:

| Switch | In A (Mvar) | Changed (Mvar) | Cost, base ($/h) | Cost, `__sad` ($/h) | Point, base | Point, `__sad` |
|---|---:|---:|---:|---:|---|---|
| 15365 | -80 | 23 | 3.74 | 3.87 | **A3** | **A4** |
| 15376 | 107; `__sad` 102 | -80 | 7.58 | 6.33 | **A4** | **A6** |
| 15366 and 15367: both low | -80 and 202; `__sad` 190 | -80 and -80 | 7.00 | 16.44 | **A5** | **A7** |
| 15366 and 15367: the other one high | | 233 and -80; `__sad` 234 | 24.58 | 22.94 | A1 | A1 |
| 15366 and 15367: both high | | 230 and 153; `__sad` 228 and 151 | 32.26 | 25.91 | A2 | A2 |
| Active power of the generators at 12173 and 154 | `__sad`: 1,105 and 500 MW | 500 and 1,059 MW | no switch | 49.38 | | **A5** |
| 13803, shallow | -20 | 0.9 | 1.66 | 1.81 | not published | not published |

A3 of `__sad` has two changes: 15366 instead of 15367 high, and the active power.

- **15366 and 15367 meet at bus 10548 and have four states together.** So there are 2 x 2 x 4 = 16 combinations on the base, and 2 x 2 x 4 x 2 = 32 on `__sad`. With 13803 it is 32 and 64.
- **The costs nearly add up.** With one cost per state, and four for 15366 with 15367, each cost is predicted from the others to within 0.03 $/h on the base and 0.07 $/h on `__sad`. The ranges are 45 and 87 $/h.
- **A is the cheapest** on both. This compares the combinations of the known states. It is not a proof that A is the global optimum.
- **Our search had missed states.** It had found 12 solutions on each, which looked complete: every combination of the states it had seen was there. Setting each branch directly then gave
  both low at 15366 and 15367, the changed state of 15376 on `__sad`, and that of 13803. A full list of combinations does not show that the list of states is full.
- **Branches with one state.** 13799, 13800, 15363, 15364, 15370, 15373, 15407 and 15408. From A we forced the plant behind each to the other side, in three ways, on both variants. Every run went back.
  That does not rule out a second state. On `__api` four of these eight branches switch.

**The negative resistance holds them, except the active-power switch.** Re-solving from the published points, 6 on the base and 8 on `__sad`:

| Change | Base | `__sad` |
|---|---:|---:|
| none | 5 | 7 |
| r = 0 on the 65 other branches with r < 0 | 5 | 7 |
| r = 0 on the 13 branches that connect generators | **1** | **2** |
| r = 0 on all 78 | 1 | 2 |

The entries are the numbers of different solutions reached. One point of each variant is lost even with nothing changed: the one that differs from A at 15365, whose barrier is too small for the options of this test. With the polish options
(`resistance_test.jl ... --tight`), A, that point and the shallow state at 13803 stay three different solutions with nothing changed and with r = 0 elsewhere, and become one with r = 0 at the 13 branches.
The two that remain on `__sad` differ in the active-power switch. The starts are known points, so this does not show that the changed problem has one optimum.

## A switch without negative resistance

On `__sad`, the generators at buses 12173 and 154, three branches apart, cost 6.54 and 6.76 $/MWh. One runs at its lower limit of 500 MW and the other takes the rest: 1,105 and 500 MW, or 500 and 1,059 MW.
The second costs 49.38 $/h more, and on the way between them the cost climbs 3.6 $/h above the dearer one. Setting all negative resistances to zero does not change this.

**Our explanation: a surplus of reactive power.** In both solutions these two generators, and others around them, are at their lower reactive limit (-120 Mvar), and absorbing more would save money. A transformer absorbs reactive power
roughly with the square of its load, so one heavily loaded unit absorbs more than two evenly loaded ones, and either of the two can be the loaded one. Two tests, from A and A5:

| Change | Solutions reached |
|---|---:|
| none | 2 |
| lower reactive limit of the two generators 300 Mvar lower | **1** |
| 300 Mvar of reactive load next to each of the two, no limit changed | **1** |
| 50 Mvar of reactive load next to each of the two | 2 |

With 300 Mvar more reactive load at each, the cost falls by 736 $/h, which confirms the surplus. We did not test the part about the square of the load by itself. These runs are not in this repository.

## All solutions

`results/<instance>/levels.tsv` lists the 32 and 64 with the shallow state included: cost, state of each switch, the cost predicted from the others, whether our search had found it before we set switches directly, and the name if
published. The others were built by confining the plants to a small part of their range, solving, releasing and solving again.

```bash
julia --project=. set_switches.jl case13659_pegase A 15376=low                        # A4
julia --project=. set_switches.jl case13659_pegase A 15367=low out.m.gz               # A5, both low
julia --project=. set_switches.jl case13659_pegase A 15365=high:0.7                   # A3; the value lies inside the range
julia --project=. set_switches.jl case13659_pegase A 13803=high:0.6                   # the shallow state
julia --project=. set_switches.jl case13659_pegase__sad A3 15366=low 15367=high:0.3   # A5: from A3, which has the active-power switch
```

The commands for the seven new points were run and give them, to 1e-3 pu in every voltage or better.

**An active-power switch can slip.** `set_switches.jl` confines reactive outputs. In 19 of the 64 solutions of `__sad`, built from a start with 154 loaded, the load went back to 12173 while the named switches held. The script now reports
such a change and tries again with the active outputs confined too. We built those 19 another way, by adding the difference between A5 and A to the solution with 12173 loaded. We checked the state of all 96 in the files themselves.

**Cost does not identify these solutions.** 8 of the 31 neighbours in the base list, and 28 of the 63 in that of `__sad`, are within 1e-7 (relative) of each other. Compare the states.

## Checks

All 14 published points pass checks 1 to 3. The largest violation at the seven new ones is 3.6e-10. The second-order necessary condition holds, the sufficient condition is not established. After crossover there is no negative curvature,
with 168 flat directions on the base and 153 on `__sad`. Under Ipopt's default options all seven go to A. MadNLP, started at each new point with a barrier parameter of 1e-6, returns to it. With 1e-4 it
also does, except from the two points at 15365 (A3 of the base, A4 of `__sad`), where it goes to A.

**LICQ fails, for a reason in the data.** Identical generators are connected to one bus by identical transformers, and all are at the same limits. Three limits on one unit also fix the voltage of the common bus, and the limits of each twin fix it again.
On the base these are 10554, 8483 and 4202 at bus 474 (voltage, and thermal limit at both ends) and 10635 and 3701 at bus 9274 (active and reactive output, voltage): three dependent rows. With 15366 and 15367 both high, as in A2, there are two more, from
12131, 5089 and 5090 at bus 7864. On `__sad` they are 433, 4535, 4537 and 12709 at bus 6181 (active and reactive output, angle difference): three rows. So the multipliers are not unique.

**The solutions without a name were checked less.** Each of the 96 was solved with Ipopt's polish options and no bound relaxation. The largest violation is 7.1e-9, and the crossover finds no negative curvature at any of them, with 168 or 174 flat directions on the base
and 153 on `__sad`. LICQ fails by three to six rows. They did not go through `verify.jl` and `second_order.jl`.

**Barriers.** Cost profiles between two solutions that differ in one switch: an output or a voltage is moved in ten steps and everything else is re-optimized, from both ends. The climb is above the dearer end. Where there is more than one value, the
other switches were in other states. Another path may climb less, and between the steps the cost was not looked at.

| Switch | Base ($/h) | `__sad` ($/h) |
|---|---:|---:|
| 15376 | 1.2, 1.2, 1.2 | 1.9, 1.9 |
| 15366 and 15367: 15367 high to both low (A to A5; A to A7) | 6.7 | 5.0 |
| 15366 and 15367: 15366 high to both low (A1 to A5; A1 to A7) | 5.6 | 11.0 |
| 15366 and 15367: 15367 high to both high (A to A2) | 5.9, 4.4; earlier, on another path, 2.0 | 7.8, 7.8; earlier 6.2 |
| 15366 and 15367: 15366 high to both high (A1 to A2) | 5.7, 5.7 | 7.0, 7.0 |
| Active power of 12173 and 154 | no switch | 3.6, 3.6, 3.6 |
| 15365 | 0.06 | 0.06 |
| 13803 | 0.002 or more | 0.001 |

- **15365 has a barrier, but ten steps are too coarse to see it.** They gave climbs from 0.09 $/h down to zero to rounding. In steps from 0.01 to 30 Mvar, starting at A3 (A4 on `__sad`), the cost rises on both sides. Towards A it is highest 10 Mvar
  away, 0.06 $/h up, and falls from there. So the earlier statement in the README, that this level of `__sad` has no barrier to A, was wrong.
- **13803 is at the edge of what we can resolve.** On `__sad` the climb is 0.001 $/h, 1e-10 of the cost. On the base the same profile failed on the side towards A. Coming from A, the cost 0.85 Mvar before the state is 0.002 $/h above the cost
  at the state.

## How the points were found

A3 and A4 of the base, and A4 and A5 of `__sad`, were found with POUNCE v0.24.1 on the polar model, without bound relaxation, and re-solved with Ipopt:

| Point | Start |
|---|---|
| A3, base | flat, first solved with every load multiplied by a random factor around 0.913 |
| A4, base | A5 of case13659_pegase__api |
| A4, `__sad` | a solution of case13659_pegase__api at 9,385,909.20 |
| A5, `__sad` | A3 of the same instance, with the surroundings of bus 5092 copied in from A |

A5 of the base, and A6 and A7 of `__sad`, were found by setting one switch of A with `set_switches.jl`. The `provenance` field of each `.json.gz` file has the details. Each recipe's last step was run again and gave the same cost. The search code is not in this repository.

## Not established

- That any of these points is a strict or global minimum.
- That the lists of states are complete. We found three of them only by forcing them.
- That the surplus of reactive power is the whole explanation of the active-power switch, and why the base does not have that switch.
- Why 15376, 15365 and the pair cost so little here, when on `__api` the same branches cost up to 192 $/h.
- Where the negative resistances come from. They are typical of the star equivalent of a three-winding transformer. If they are an artefact of that conversion, so are the optima they hold; they are optima of the PGLib file as published.
