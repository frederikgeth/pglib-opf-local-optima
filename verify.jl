# Checks 1-3 for the published points of one instance.
#
#   julia --project=. verify.jl INSTANCE [POINT ...]      e.g.  julia --project=. verify.jl case1888_rte
#
# For each point (all published points of the instance if none are given):
#   1. Data: the network in points/INSTANCE/X.m.gz equals the one PowerModels builds from the unmodified
#      PGLib-OPF v23.07 file (every field except bus vm/va and gen pg/qg). X.json.gz holds the same point.
#   2. Feasibility: PowerModels' AC OPF (ACPPowerModel, build_opf) on the PGLib file, with every constraint
#      evaluated at the point. Reports the objective there and the largest violation, in the units of the
#      constraint as PowerModels writes it (pu; pu² for the thermal limits p² + q² <= rate²).
#   3. Restart: Ipopt warm-started from the point (primal values), once with polish options (tol 1e-9,
#      mu_init 1e-6, bound_push 1e-8, bound_frac 1e-8) and once with default options. Ipopt "stays" if the
#      returned objective is within 1e-8 (relative) of the point's. Between 1e-8 and 1e-7 the output says "drifts":
#      levels of one instance can be that close, so compare the states (states.jl) before calling it the same point.
#      Otherwise the output names the published point it lands on, if any (the closest within 1e-7).
#      Staying under polish options shows that the point is stationary (a KKT point) to Ipopt's tolerance. It
#      does not show that it is a minimum: that is check 4 (second_order.jl).
#      On case9241_pegase__api the polish options are tol 1e-8 with stricter pivoting (src/common.jl).
#      The default-options restart is reported for information; it re-centres the iterate (mu_init 0.1) and
#      can land on a neighbouring optimum.
# Exit status 1 if any point fails check 1, check 2 (violation above 1e-5) or the restart under polish options.
include(joinpath(@__DIR__, "src", "common.jl"))

const FEAS_TOL = 1e-5; const STAY_TOL = 1e-8; const DRIFT_TOL = 1e-7

function point_values(pm, pt, fl)
    vals = Dict{VariableRef,Float64}()
    each(x) = ((a, x[a]) for a in axes(x, 1))
    for (i, v) in each(PM.var(pm, :vm)); vals[v] = pt["bus"]["$i"]["vm"]; end
    for (i, v) in each(PM.var(pm, :va)); vals[v] = pt["bus"]["$i"]["va"]; end
    for (k, v) in each(PM.var(pm, :pg)); vals[v] = pt["gen"]["$k"]["pg"]; end
    for (k, v) in each(PM.var(pm, :qg)); vals[v] = pt["gen"]["$k"]["qg"]; end
    for ((l, i, j), v) in each(PM.var(pm, :p)); vals[v] = i == PM.ref(pm, :branch, l)["f_bus"] ? fl["$l"]["pf"] : fl["$l"]["pt"]; end
    for ((l, i, j), v) in each(PM.var(pm, :q)); vals[v] = i == PM.ref(pm, :branch, l)["f_bus"] ? fl["$l"]["qf"] : fl["$l"]["qt"]; end
    return vals
end

function check(inst, X, orig, published)
    println("\n== $inst, point $X")
    base = orig["baseMVA"]; pt = read_point_m(inst, X); js = read_point_json(inst, X)
    ok = true

    dd, where = data_diff(orig, pt)
    s = js["solution"]
    dj = max(maximum(abs(s["bus"][i]["vm"] - b["vm"]) + abs(s["bus"][i]["va"] - b["va"]) for (i, b) in pt["bus"] if haskey(s["bus"], i)),
             maximum(abs(s["gen"][k]["pg"] - g["pg"]) + abs(s["gen"][k]["qg"] - g["qg"]) for (k, g) in pt["gen"] if haskey(s["gen"], k)))
    @printf("  1. data: network in %s.m.gz vs PGLib file: max difference %.1e%s; %s.json.gz vs %s.m.gz: max difference %.1e\n",
            X, dd, dd > 0 ? " (at $where)" : "", X, X, dj)
    (dd > 1e-9 || dj > 1e-9) && (ok = false; println("     FAIL"))

    pm = PM.instantiate_model(orig, ACPPowerModel, PM.build_opf)
    d, fl = with_start(orig, pt)
    vals = point_values(pm, pt, fl)
    length(vals) == num_variables(pm.model) || error("the point does not give a value to every model variable")
    rep = primal_feasibility_report(pm.model, vals; atol = 0.0, skip_missing = true)
    worst = isempty(rep) ? 0.0 : maximum(values(rep))
    obj = JuMP.value(v -> vals[v], objective_function(pm.model))
    @printf("  2. feasibility: objective at the point %.4f (published %.4f); %d constraints; max violation %.2e (pu; pu² for thermal limits)\n",
            obj, js["objective"], num_constraints(pm.model; count_variable_in_set_constraints = true), worst)
    if worst > 0
        con, v = first(sort(collect(rep); by = last, rev = true))
        @printf("     largest: %.2e  %s\n", v, first(replace(sprint(show, con), r"\s+" => " "), 120))
    end
    worst > FEAS_TOL && (ok = false; println("     FAIL"))

    stays = Dict{String,Bool}()
    for (lab, opts) in (("polish options", polish_options(inst)), ("default options", Pair{String,Any}[]))
        r = PM.solve_ac_opf(d, ipopt(opts...))
        if haskey(r, "solution") && haskey(r["solution"], "gen")
            dp, dv = drift(r["solution"], pt, base); rel = (r["objective"] - obj) / obj
            stays[lab] = abs(rel) <= STAY_TOL
            gap(Y) = abs(r["objective"] / published[Y] - 1)
            near = sort([Y for Y in keys(published) if Y != X && gap(Y) <= DRIFT_TOL]; by = gap)
            solved = r["termination_status"] in (LOCALLY_SOLVED, ALMOST_LOCALLY_SOLVED); stays[lab] &= solved
            verdict = !solved ? "NO SOLUTION (the solver failed; the objective is that of its last iterate)" : stays[lab] ? "stays" : abs(rel) <= DRIFT_TOL && (isempty(near) || gap(near[1]) > abs(rel)) ? "drifts (within 1e-7, not 1e-8)" :
                      isempty(near) ? "MOVES (to no published point)" : "MOVES to the objective of point $(near[1])" * (gap(near[1]) > STAY_TOL ? " (within 1e-7, not 1e-8)" : "")
            @printf("  3. restart, %-15s: %-21s %4d s  objective %.4f (%+.1e rel.)  max|Δpg| %.2g MW  max|Δvm| %.1e  → %s\n",
                    lab, r["termination_status"], round(Int, r["solve_time"]), r["objective"], rel, dp, dv, verdict)
        else
            stays[lab] = false; @printf("  3. restart, %-15s: %s, no solution\n", lab, r["termination_status"])
        end
        flush(stdout)
    end
    stays["polish options"] || (ok = false)
    @printf("  summary %s %s: data %s, max violation %.1e, stationary under polish restart: %s, stays under default restart: %s → checks 1-3 %s\n",
            inst, X, dd <= 1e-9 && dj <= 1e-9 ? "ok" : "MISMATCH", worst, stays["polish options"] ? "yes" : "no",
            stays["default options"] ? "yes" : "no", ok ? "PASS" : "FAIL")
    return ok
end

inst = instance_arg(ARGS[1]); pts = length(ARGS) > 1 ? ARGS[2:end] : points_of(inst)
orig = PM.parse_file(pglib_file(inst))
println("$inst: PGLib-OPF $PGLIB_TAG file verified by SHA-256; $(length(orig["bus"])) buses, $(length(orig["gen"])) generators, $(length(orig["branch"])) branches")
println("PowerModels $(pkgversion(PowerModels)), JuMP $(pkgversion(JuMP)), Ipopt.jl $(pkgversion(Ipopt)), Julia $VERSION")
published = Dict(Y => read_point_json(inst, Y)["objective"] for Y in points_of(inst))
allok = all([check(inst, X, orig, published) for X in pts])
exit(allok ? 0 : 1)
