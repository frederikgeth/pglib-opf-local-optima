# Do negative branch resistances hold the switches of an instance? Set r = 0 on some branches and re-solve from every point.
#
#   julia --project=. resistance_test.jl INSTANCE MODE [POINT ...]      MODE = none | candidates | others | all | list
#   A POINT can also be a .m or .m.gz file in the format of points/. Without points: all published ones.
#
# With r < 0, more current means more active power out of the branch, so a generator that feeds the network through one such branch gains from
# reactive flow in either direction and can have an optimum at each reactive limit.
#   none        nothing changed (control: the points must stay different)
#   candidates  r = 0 on every r < 0 branch that alone connects a generator bus, or a bus to which only such generator buses attach (a plant)
#   others      r = 0 on all other branches with r < 0 (control)
#   all         r = 0 on every branch with r < 0
#   list        no solve: total reactive output (Mvar) of the generators behind each candidate, at each point
# If the points end in one solution with `candidates` and stay different with the controls, those resistances hold the switches.
# The starts are known points: ending together does not show that the changed problem has one optimum.
include(joinpath(@__DIR__, "src", "common.jl"))
const MODE = ARGS[2]; MODE in ("none", "candidates", "others", "all", "list") || error("MODE is none, candidates, others, all or list")
const RESOLVE = ["tol" => 1e-8, "mu_init" => 1e-4, "bound_push" => 1e-8, "bound_frac" => 1e-8]

"Branches with r < 0, and for each candidate the generator buses it feeds."
function candidates(ref)
    gen = Set(g["gen_bus"] for g in values(ref[:gen])); arcs = Dict(i => [(l, j) for (l, _, j) in a] for (i, a) in ref[:bus_arcs])
    neg = sort([l for (l, b) in ref[:branch] if b["br_r"] < 0]); fed = Dict{Int,Vector{Int}}()
    for l in neg, i in (ref[:branch][l]["f_bus"], ref[:branch][l]["t_bus"])
        haskey(fed, l) && continue
        o = [j for (k, j) in arcs[i] if k != l]
        if isempty(o); i in gen && (fed[l] = [i])
        elseif all(u -> u in gen && length(arcs[u]) == 1, o); fed[l] = sort(unique([o; i in gen ? [i] : Int[]])); end
    end
    neg, fed
end

"Reactive output behind each candidate branch, per point. A switch shows as two separate values."
function list(inst, names)
    orig = PM.parse_file(pglib_file(inst)); _, fed = candidates(PM.build_ref(deepcopy(orig))[:it][:pm][:nw][0]); L = sort(collect(keys(fed)))
    gens = Dict(l => [k for (k, g) in orig["gen"] if g["gen_status"] != 0 && g["gen_bus"] in fed[l]] for l in L); tot(l, p, f) = orig["baseMVA"] * sum(p["gen"][k][f] for k in gens[l])
    println("$inst: reactive output (Mvar) of the generators behind each candidate branch")
    for l in L; @printf("  branch %-6d r = %9.6f pu, range %7.1f to %6.1f, generators at %s\n", l, orig["branch"]["$l"]["br_r"], tot(l, orig, "qmin"), tot(l, orig, "qmax"), join(fed[l], ", ")); end
    println("  ", rpad("point", 42), join(lpad.(L, 8)))
    for X in names; p = read_point(inst, X); println("  ", rpad(first(basename(X), 40), 42), join(@sprintf("%8.1f", tot(l, p, "qg")) for l in L)); end
end

function main(inst, names)
    orig = PM.parse_file(pglib_file(inst)); ref = PM.build_ref(deepcopy(orig))[:it][:pm][:nw][0]; neg, fed = candidates(ref)
    ch = MODE == "candidates" ? sort(collect(keys(fed))) : MODE == "others" ? setdiff(neg, keys(fed)) : MODE == "all" ? neg : Int[]
    println("$inst, $MODE: $(length(neg)) branches with r < 0, of which $(length(fed)) candidates; r set to 0 on $(length(ch))")
    MODE == "candidates" && for l in ch; println("  branch $l ($(ref[:branch][l]["f_bus"])-$(ref[:branch][l]["t_bus"])), r = $(ref[:branch][l]["br_r"]) pu, feeds generators at $(join(fed[l], ", "))"); end
    net = deepcopy(orig); for l in ch; net["branch"]["$l"]["br_r"] = 0.0; end
    E = []
    for X in names
        # the flows in the start values are those of the changed network at the point's voltages
        pt = read_point(inst, X); for l in ch; pt["branch"]["$l"]["br_r"] = 0.0; end
        r = PM.solve_ac_opf(with_start(net, pt)[1], ipopt(RESOLVE...)); st = r["termination_status"]; ok = st in (LOCALLY_SOLVED, ALMOST_LOCALLY_SOLVED)
        @printf("  from %-40s %-22s objective %.4f\n", first(basename(X), 40), st, r["objective"]); flush(stdout)
        ok && push!(E, (r["objective"], Dict(i => b["vm"] for (i, b) in r["solution"]["bus"])))
    end
    G = []; for e in E; any(g -> maximum(abs(g[2][i] - e[2][i]) for i in keys(e[2])) < 1e-3, G) || push!(G, e); end
    println("$inst, $MODE: $(length(names)) starts, $(length(E)) solved, $(length(G)) different end points (more than 1e-3 pu apart in some voltage)")
end
inst = instance_arg(ARGS[1]); (MODE == "list" ? list : main)(inst, length(ARGS) > 2 ? ARGS[3:end] : points_of(inst))
