# Build a combination of switches from a known point, with Ipopt alone.
#
#   julia --project=. set_switches.jl INSTANCE POINT BRANCH=low|high[:SHARE] ... [OUT.m.gz]
#   e.g. julia --project=. set_switches.jl case9241_pegase A 15303=low 15315=low
#
# A switch is the reactive output of the generators behind one branch with r < 0 (`resistance_test.jl INSTANCE list` prints them, see docs/switches.md).
# The script confines each generator behind a named branch to the lowest or highest SHARE of its reactive range (default 0.05), and those behind the
# other such branches to within 0.05 of their range around the output at POINT. It solves, restores all limits, and solves again with the polish options.
# The first solve starts from a barrier parameter of 1e-2; if the combination does not hold, it is tried once more from 1e-6. If it holds but a generator's active
# output changed too, it is tried once more from 1e-6 with every active output confined to within 0.05 of its range as well.
# "Something else" is what was not named: the reactive output behind another such branch moved by more than MOVED of its range, or a generator's active output by
# more than MOVED of its range and MOVED_MW. The result may then be a different combination than the one asked for. Example: from A3 of case13659_pegase__sad, 15376=low
# with the first setting alone also moves 600 MW between two generators. Such a move can also belong to the named switch, so the script reports it and leaves the judgement to you.
# Exit code: 0 the combination holds and nothing else changed; 2 it holds, but something else changed; 1 it does not hold.
# It was made for switches of one generator whose two values are at or near its reactive limits, as on case9241_pegase. Where a plant's values lie inside its
# range, as on case13659_pegase__api, the solve can run into its iteration limit and the test of the side can reject the right point; compare the cost.
# It reports whether the named outputs stayed on their side. OUT gets the result, in the format of points/. POINT can also be a .m or .m.gz file.
include(joinpath(@__DIR__, "src", "common.jl"))
const MOVED, MOVED_MW = 0.1, 20.0   # between published points that differ by reactive switches no generator moves by more than 0.05 of its range or 10 MW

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
    "What changed between the start and `s` without being named, as text."
    function others(s)
        P, Q = String[], String[]
        for l in sort(collect(setdiff(keys(gens), keys(want))))
            q(p) = base * sum(p["gen"][k]["qg"] for k in gens[l]); r = base * sum(orig["gen"][k]["qmax"] - orig["gen"][k]["qmin"] for k in gens[l])
            abs(q(s) - q(pt)) > MOVED * r && push!(Q, @sprintf("branch %d: %.1f -> %.1f Mvar", l, q(pt), q(s)))
        end
        for k in sort(collect(keys(orig["gen"])); by = x -> parse(Int, x))
            g = orig["gen"][k]; g["gen_status"] == 0 && continue; a, b = base * pt["gen"][k]["pg"], base * s["gen"][k]["pg"]
            abs(b - a) > max(MOVED_MW, MOVED * base * (g["pmax"] - g["pmin"])) && push!(P, @sprintf("generator %s at bus %d: %.1f -> %.1f MW", k, g["gen_bus"], a, b))
        end
        P, Q
    end
    netp = deepcopy(net)
    for (k, g) in netp["gen"]
        g["gen_status"] == 0 && continue; lo, hi = g["pmin"], g["pmax"]; p = clamp(pt["gen"][k]["pg"], lo, hi)
        g["pmin"] = max(lo, p - 0.05 * (hi - lo)); g["pmax"] = min(hi, p + 0.05 * (hi - lo))
    end
    @printf("%s from %s, %s\n", inst, basename(X), join(sets, " ")); local new; ok = false; kept = nothing
    for (mu, d, lab) in ((1e-2, net, ""), (1e-6, net, ""), (1e-6, netp, ", active power too"))
        d === netp ? (kept === nothing && break) : kept !== nothing && continue   # the last try only if active power changed, and then at once
        r1 = run(d, start, "tol" => 1e-8, "mu_init" => mu, "bound_push" => 1e-8, "bound_frac" => 1e-8, "max_iter" => 500, (inst in HARD ? PIVOT : [])...)
        @printf("  confined, mu_init %.0e%s  %-22s objective %.4f\n", mu, lab, r1["termination_status"], r1["objective"])
        haskey(r1["solution"], "gen") || continue
        r2 = run(orig, move(r1["solution"]), polish_options(inst)..., "max_iter" => 1000); st = r2["termination_status"]; haskey(r2["solution"], "gen") || continue
        new = move(r2["solution"]); ok = st in (LOCALLY_SOLVED, ALMOST_LOCALLY_SOLVED)
        @printf("  released                 %-22s objective %.4f\n", st, r2["objective"])
        for l in sort(collect(keys(want)))
            q(p) = base * sum(p["gen"][k]["qg"] for k in gens[l]); side, share = want[l]; lo, hi = (base * sum(orig["gen"][k][f] for k in gens[l]) for f in ("qmin", "qmax"))
            # on its side: still within the share it was confined to, with 5 % of the range to spare
            on = side == "low" ? q(new) <= lo + (share + 0.05) * (hi - lo) : q(new) >= hi - (share + 0.05) * (hi - lo); ok &= on
            @printf("  branch %d: %.1f -> %.1f Mvar (range %.1f to %.1f), %s\n", l, q(pt), q(new), lo, hi, on ? "stays $side" : "did NOT stay $side")
        end
        ok || continue
        P, Q = others(new); foreach(c -> println("  ALSO CHANGED, not asked for: ", c), [P; Q])
        (kept === nothing || isempty(P)) && (kept = (new, [P; Q])); isempty(P) && break
    end
    kept === nothing && (println("  => the combination does not hold"); exit(1))
    new, ch = kept
    dv, i = findmax(Dict(i => abs(new["bus"][i]["vm"] - b["vm"]) for (i, b) in pt["bus"]))
    @printf("  largest voltage change from %s: %.4f pu at bus %s\n", basename(X), dv, i)
    println(isempty(ch) ? "  => the combination holds" : "  => the named switches hold, but something else changed too ($(length(ch)) above): this may be a different combination")
    for Y in points_of(inst) # say so if it is one of the published points
        p = read_point(inst, Y); maximum(abs(new["bus"][i]["vm"] - b["vm"]) for (i, b) in p["bus"]) < 1e-3 && println("  this is the published point $Y")
    end
    code = isempty(ch) ? 0 : 2; out === nothing && return code
    io = IOBuffer(); PM.export_matpower(io, new); s = take!(io); write(out, endswith(out, ".gz") ? transcode(GzipCompressor, s) : s); println("  written to $out")
    code
end
isout(a) = endswith(a, ".m.gz") || endswith(a, ".m"); rest = ARGS[3:end]
exit(main(instance_arg(ARGS[1]), ARGS[2], filter(!isout, rest), (o = filter(isout, rest); isempty(o) ? nothing : only(o))))
