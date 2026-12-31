# Which limits hold at each point of an instance, and which groups of them ("switches") the points are combinations of.
#
#   julia --project=. states.jl INSTANCE [POINT ...]      e.g.  julia --project=. states.jl case13659_pegase__api
#   A POINT can also be a .m or .m.gz file in the format of points/. Without arguments: all published points of the instance.
#
# 1. State of a point. Per generator bus: total reactive output at the upper limit (U), the lower limit (L) or between (.). Per branch at
#    its MVA limit: the sign of the reactive flow at the more loaded end (+ or -). Only what differs between the points is listed.
#    A generator that stays near one and the same limit in every point is left out: it drifts across the tolerance and has no state.
#    Points with equal states count as one solution. As a check, points closer than SAME pu in every voltage are listed too: the two
#    descriptions should agree, and the script says where they do not.
# 2. Switches. Two limits belong to one switch if they always change together, or if a combination of their states is missing although at least
#    NEXP points would show it if they were independent. Switches whose costs do not add up are merged while that lowers the error
#    of predicting each point from the others by a quarter or more.
# 3. Cost. Each state of a switch gets one cost; the cost of a point is the sum. "Left out": each point predicted from the others.
#    With few points the costs may not be determined, and grouping is a guess: the script prints how many parameters the points support.
# This describes the points it is given. It does not show that other states or combinations do not exist.
include(joinpath(@__DIR__, "src", "common.jl"))
using LinearAlgebra
const QTOL = 0.05        # Mvar from a reactive limit that counts as at the limit
const DRIFT = 5QTOL      # a generator never further than this from one limit has no state
const STOL = 1e-4        # relative, branch flow against its MVA limit
const SAME = 1e-3        # pu
const NEXP = 3

function read_state_data(inst, X, orig)
    p = read_point(inst, X); base = orig["baseMVA"]; fl = PM.calc_branch_flow_ac(p)["branch"]
    q = Dict{Int,Vector{Float64}}()                  # per generator bus: output, lower and upper limit (Mvar)
    for (k, g) in orig["gen"]; g["gen_status"] == 0 && continue; v = get!(q, g["gen_bus"], zeros(3)); v .+= base .* [p["gen"][k]["qg"], g["qmin"], g["qmax"]]; end
    s = Dict{String,Tuple{Float64,Float64}}()        # per limited branch: loading and Mvar at the more loaded end
    for (l, b) in orig["branch"]
        (b["br_status"] == 0 || get(b, "rate_a", 0.0) <= 0) && continue
        f = fl[l]; from = hypot(f["pf"], f["qf"]) >= hypot(f["pt"], f["qt"])
        s[l] = (from ? hypot(f["pf"], f["qf"]) : hypot(f["pt"], f["qt"])) / b["rate_a"], base * (from ? f["qf"] : f["qt"])
    end
    cost = sum(g["gen_status"] == 0 || isempty(g["cost"]) ? 0.0 : evalpoly(p["gen"][k]["pg"], reverse(g["cost"])) for (k, g) in orig["gen"])
    (name = X, cost = cost, q = q, s = s, vm = Dict(i => b["vm"] for (i, b) in p["bus"] if b["bus_type"] != 4))
end

"Labels, status characters (points x limits) of every limit whose status differs between points."
function features(P, orig)
    L = String[]; Z = Vector{Char}[]
    for i in sort(collect(keys(P[1].q)))
        v = [p.q[i] for p in P]; v[1][3] - v[1][2] > 1e-3 || continue
        z = [hi - q <= QTOL ? 'U' : q - lo <= QTOL ? 'L' : '.' for (q, lo, hi) in v]; allequal(z) && continue
        !('U' in z && 'L' in z) && all(min(hi - q, q - lo) <= DRIFT for (q, lo, hi) in v) && continue
        push!(L, "gen@$i"); push!(Z, z)
    end
    for l in sort(collect(keys(P[1].s)); by = x -> parse(Int, x))
        z = [p.s[l][1] >= 1 - STOL ? (p.s[l][2] > 0 ? '+' : '-') : '.' for p in P]; allequal(z) && continue
        push!(L, "branch $l ($(orig["branch"][l]["f_bus"])-$(orig["branch"][l]["t_bus"]))"); push!(Z, z)
    end
    L, isempty(Z) ? fill('.', length(P), 0) : reduce(hcat, Z)
end

design(S, K) = hcat(ones(size(S, 1)), [Float64.(S[:, j] .== q) for j in eachindex(K) for q in 2:K[j]]...)
"Additive cost model: rank, residuals, and the error at each solution when it is predicted from the others (nothing where they do not determine it)."
function fit(S, K, y)
    A = design(S, K); F = svd(A); r = count(>(1e-9F.S[1]), F.S); Q = F.U[:, 1:r]; h = vec(sum(abs2, Q; dims = 2)); e = y - Q * (Q' * y)
    (rank = r, npar = size(A, 2), w = pinv(A) * y, res = abs.(e), out = [h[k] < 1 - 1e-8 ? abs(e[k]) / (1 - h[k]) : nothing for k in eachindex(y)])
end

"Group the limits (columns of Z, one row per solution) into switches; returns groups, their states, the state numbers and the reasons for merging."
function switches(L, Z, y)
    n, m = size(Z); par = collect(1:m); root(i) = par[i] == i ? i : (par[i] = root(par[i])); why = String[]
    for i in 1:m, j in i+1:m
        a, b = Z[:, i], Z[:, j]; seen = Set(zip(a, b)); together = length(seen) == length(unique(a)) == length(unique(b))
        missed = [(u, v) for u in unique(a) for v in unique(b) if !((u, v) in seen) && count(==(u), a) * count(==(v), b) / n >= NEXP]
        (together || !isempty(missed)) && root(i) != root(j) || continue
        push!(why, together ? "$(L[i]) and $(L[j]) always change together" : "$(L[i])=$(missed[1][1]) with $(L[j])=$(missed[1][2]) never seen"); par[root(j)] = root(i)
    end
    t = count(endswith("always change together"), why); t > 4 && (filter!(!endswith("always change together"), why); pushfirst!(why, "$t pairs of limits always change together"))
    G = [findall(k -> root(k) == r, 1:m) for r in unique(root.(1:m))]
    enc(G) = (st = [unique([String(Z[i, g]) for i in 1:n]) for g in G]; (st, [findfirst(==(String(Z[i, g])), st[j]) for i in 1:n, (j, g) in enumerate(G)]))
    # only while at least 80 % of the solutions stay predictable from the others
    score(G) = (q = enc(G); E = filter(!isnothing, fit(q[2], length.(q[1]), y).out); length(E) >= 0.8n && !isempty(E) ? sum(E) / length(E) : Inf); best = isempty(G) ? 0.0 : score(G)
    while length(G) > 1 && isfinite(best) && best > 0.05
        fuse(T) = [[G[k] for k in eachindex(G) if !(k in T)]; [sort(reduce(vcat, G[collect(T)]))]]; g = length(G)
        b, T = minimum((score(fuse(T)), T) for T in ((i, j) for i in 1:g for j in i+1:g))
        if b > 0.75best && g > 2; b, T = minimum((score(fuse(T)), T) for T in ((i, j, k) for i in 1:g for j in i+1:g for k in j+1:g)); end
        b <= 0.75best || break
        push!(why, "$(join([join(L[G[t]], " ") for t in T], " with ")): costs do not add up, error $(round(best; digits = 3)) -> $(round(b; digits = 3)) \$/h"); G = fuse(T); best = b
    end
    sort!(G; by = g -> -length(g)); st, S = enc(G); (G, st, S, why)
end

function states(inst, names)
    orig = PM.parse_file(pglib_file(inst)); P = [read_state_data(inst, X, orig) for X in names]; L, Z = features(P, orig); sg = [String(Z[i, :]) for i in eachindex(P)]
    U = unique(sg); J = [findfirst(==(u), sg) for u in U]; lab(p) = first(replace(basename(p.name), ".m.gz" => "", ".m" => ""), 50)
    dv(a, b) = maximum(abs(a.vm[i] - b.vm[i]) for i in keys(a.vm))
    println("$inst: $(length(P)) points, $(length(U)) different solutions")
    for i in eachindex(P), j in i+1:length(P)
        same = dv(P[i], P[j]) < SAME
        same != (sg[i] == sg[j]) && @printf("  CHECK %s and %s: %s states but max|Δvm| %.1e pu, cost difference %.4f\n", lab(P[i]), lab(P[j]), sg[i] == sg[j] ? "equal" : "different", dv(P[i], P[j]), P[j].cost - P[i].cost)
    end
    isempty(L) && return println("  no limit differs between these points: they are one solution, or differ in something this script does not look at")
    y = [P[j].cost for j in J]; y0 = minimum(y); G, st, S, why = switches(L, Z[J, :], y .- y0); K = length.(st); f = fit(S, K, y .- y0)
    println("  $(length(G)) switches with $(join(K, ", ")) states; $(prod(K)) combinations, $(length(U)) seen"); foreach(w -> println("  merged: ", w), why)
    det = f.rank == f.npar; short(s, n) = length(s) > n ? first(s, n - 3) * "..." : s
    length(U) < 4 && println("  only $(length(U)) solutions: limits that differ cannot be told apart, whether they belong together or not")
    det || println("  COSTS NOT DETERMINED: $(f.npar) parameters, the points support $(f.rank). The states below are facts, the grouping and the state costs are not.")
    for (j, g) in enumerate(G)
        println("\n  switch $j: ", short(join(L[g], ", "), 150), length(g) > 8 ? "  [$(length(g)) limits]" : ""); off = 1 + sum(K[1:j-1] .- 1; init = 0)
        for q in 1:K[j]; println("    state $q  ", rpad(short(st[j][q], 24), 26), rpad("$(count(==(q), S[:, j])) solutions", 14), q == 1 ? "reference" : det ? @sprintf("%+.2f \$/h", f.w[off+q-1]) : ""); end
    end
    println("\n  solution (first point with it)                       cost  above cheapest  states  model  left out")
    for k in sortperm(y); @printf("  %-50s %14.4f %10.4f   %s  %s  %s\n", lab(P[J[k]]), y[k], y[k] - y0, join(S[k, :], ","), det ? @sprintf("%.3f", f.res[k]) : "-", det && f.out[k] !== nothing ? @sprintf("%.3f", f.out[k]) : "-"); end
    E = sort(Float64[e for e in f.out if e !== nothing])
    det && !isempty(E) && @printf("  predicted from the others: %d of %d solutions, error median %.3f, largest %.3f \$/h\n", length(E), length(y), E[cld(end, 2)], E[end])
end
inst = instance_arg(ARGS[1]); states(inst, length(ARGS) > 1 ? ARGS[2:end] : points_of(inst))
