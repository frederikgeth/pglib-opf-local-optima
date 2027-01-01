# Build a combination of switches from a known point, with Ipopt alone.
#
#   julia --project=. set_switches.jl INSTANCE POINT BRANCH=low|high[:SHARE] ... [OUT.m.gz]
#   e.g. julia --project=. set_switches.jl case9241_pegase A 15303=low 15315=low
#
# A switch is the reactive output of the generators behind one branch with r < 0 (`resistance_test.jl INSTANCE list` prints them, see docs/switches.md).
# The script confines each generator behind a named branch to the lowest or highest SHARE of its reactive range (default 0.05), and those behind the
# other such branches to within 0.05 of their range around the output at POINT. It solves, restores all limits, and solves again with the polish options.
# The first solve starts from a barrier parameter of 1e-2; if the combination does not hold, it is tried once more from 1e-6.
# It was made for switches of one generator whose two values are at or near its reactive limits, as on case9241_pegase. Where a plant's values lie inside its
# range, as on case13659_pegase__api, the solve can run into its iteration limit and the test of the side can reject the right point; compare the cost.
# It reports whether the named outputs stayed on their side. OUT gets the result, in the format of points/. POINT can also be a .m or .m.gz file.
include(joinpath(@__DIR__, "src", "common.jl"))

function main(inst, X, sets, out)
    orig = PM.parse_file(pglib_file(inst)); pt = read_point(inst, X); base = orig["baseMVA"]
    _, fed = candidates(PM.build_ref(deepcopy(orig))[:it][:pm][:nw][0]); gens = Dict(l => [k for (k, g) in orig["gen"] if g["gen_status"] != 0 && g["gen_bus"] in b] for (l, b) in fed)
    isempty(sets) && error("name at least one switch, as BRANCH=low or BRANCH=high")
    want = Dict{Int,Tuple{String,Float64}}()
    for s in sets
        m = match(r"^(\d+)=(low|high)(?::([0-9.]+))?$", s); m === nothing && error("cannot read $s; expected BRANCH=low or BRANCH=high, with an optional :SHARE")
        l = parse(Int, m[1]); haskey(fed, l) || error("branch $l is not a candidate; choose from $(join(sort(collect(keys(fed))), ", "))")
        want[l] = (m[2], m[3] === nothing ? 0.05 : parse(Float64, m[3]))
    end
    net, start = deepcopy(orig), deepcopy(pt)
    for (l, K) in gens, k in K
        g = net["gen"][k]; lo, hi = g["qmin"], g["qmax"]; r = hi - lo; q = pt["gen"][k]["qg"]; side, share = get(want, l, ("", 0.05))
        side == "low" ? (g["qmax"] = lo + share * r) : side == "high" ? (g["qmin"] = hi - share * r) : (g["qmin"] = max(lo, q - share * r); g["qmax"] = min(hi, q + share * r))
        start["gen"][k]["qg"] = clamp(q, g["qmin"], g["qmax"])
    end
    run(d, p, opts...) = PM.solve_ac_opf(with_start(d, p)[1], ipopt(opts...))
    move(s) = (p = deepcopy(pt); for (i, b) in s["bus"]; p["bus"][i]["vm"] = b["vm"]; p["bus"][i]["va"] = b["va"]; end; for (k, g) in s["gen"]; p["gen"][k]["pg"] = g["pg"]; p["gen"][k]["qg"] = g["qg"]; end; p)
    @printf("%s from %s, %s\n", inst, basename(X), join(sets, " ")); local new; ok = false
    for mu in (1e-2, 1e-6)
        r1 = run(net, start, "tol" => 1e-8, "mu_init" => mu, "bound_push" => 1e-8, "bound_frac" => 1e-8, "max_iter" => 500)
        @printf("  confined, mu_init %.0e  %-22s objective %.4f\n", mu, r1["termination_status"], r1["objective"])
        haskey(r1["solution"], "gen") || continue
        r2 = run(orig, move(r1["solution"]), POLISH..., "max_iter" => 1000); st = r2["termination_status"]; haskey(r2["solution"], "gen") || continue
        new = move(r2["solution"]); ok = st in (LOCALLY_SOLVED, ALMOST_LOCALLY_SOLVED)
        @printf("  released                 %-22s objective %.4f\n", st, r2["objective"])
        for l in sort(collect(keys(want)))
            q(p) = base * sum(p["gen"][k]["qg"] for k in gens[l]); side, share = want[l]; lo, hi = (base * sum(orig["gen"][k][f] for k in gens[l]) for f in ("qmin", "qmax"))
            # on its side: still within the share it was confined to, with 5 % of the range to spare
            on = side == "low" ? q(new) <= lo + (share + 0.05) * (hi - lo) : q(new) >= hi - (share + 0.05) * (hi - lo); ok &= on
            @printf("  branch %d: %.1f -> %.1f Mvar (range %.1f to %.1f), %s\n", l, q(pt), q(new), lo, hi, on ? "stays $side" : "did NOT stay $side")
        end
        ok && break
    end
    ok || (println("  => the combination does not hold"); exit(1))
    dv, i = findmax(Dict(i => abs(new["bus"][i]["vm"] - b["vm"]) for (i, b) in pt["bus"]))
    @printf("  largest voltage change from %s: %.4f pu at bus %s\n  => the combination holds\n", basename(X), dv, i)
    for Y in points_of(inst) # say so if it is one of the published points
        p = read_point(inst, Y); maximum(abs(new["bus"][i]["vm"] - b["vm"]) for (i, b) in p["bus"]) < 1e-3 && println("  this is the published point $Y")
    end
    out === nothing && return
    io = IOBuffer(); PM.export_matpower(io, new); s = take!(io); write(out, endswith(out, ".gz") ? transcode(GzipCompressor, s) : s); println("  written to $out")
end
isout(a) = endswith(a, ".m.gz") || endswith(a, ".m"); rest = ARGS[3:end]
main(instance_arg(ARGS[1]), ARGS[2], filter(!isout, rest), (o = filter(isout, rest); isempty(o) ? nothing : only(o)))
