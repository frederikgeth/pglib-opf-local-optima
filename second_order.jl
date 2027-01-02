# Check 4: first- and second-order conditions at a published point, in PowerModels' own AC OPF model.
#
#   julia --project=. second_order.jl INSTANCE POINT        e.g.  julia --project=. second_order.jl case1888_rte B
#   ACT=1e-4 julia --project=. second_order.jl ...          activity tolerance (default 1e-6)
#
# Steps:
#  1. Build PowerModels' ACP OPF (ACPPowerModel, build_opf) on the unmodified PGLib file, warm-start it from the
#     point and polish with Ipopt (tol 1e-9, mu_init 1e-6, bound_push/frac 1e-8). The objective must stay
#     within 1e-6 (relative) of the published one.
#  2. Stationarity with JuMP's sign convention: |grad f - J'y - z|_inf.
#  3. Classify inequality rows and bounds as inactive (slack > ACT), strongly active (slack <= ACT and
#     |multiplier| >= 1e-3) or weakly active. Ipopt returns a barrier solution with slack x multiplier of about
#     1e-8, so a slack below 1e-6 implies a multiplier above 1e-2: "0 weakly active" is expected and is not
#     evidence of strict complementarity. The table of slacks and multipliers printed next shows how many
#     constraints sit in the band (slack 1e-6 to 1e-3) that the barrier solution cannot classify.
#  4. Reduced Hessian of the Lagrangian on the tangent space of the active constraints. The branch flow
#     variables are eliminated first: each Ohm's-law row defines exactly one flow variable, so
#     Z1 = [I; -P^{-1} J_def,X] is sparse and exact. Then Z2 = null(A Z1) by sparse QR, and the eigenvalues of
#     Z2'(Z1' H Z1)Z2 are computed densely. LICQ holds if the active rows (after elimination) have full rank.
#     Computed for:
#       a. the strongly active set at ACT (the test for the second-order conditions if the classification is right);
#       b. as a, with the exact symmetries of the model removed: reactive power moved between interior
#          generators on the same bus, and active power moved between interior same-bus generators with
#          identical linear cost. Near-zero eigenvalues that remain are flat directions that are not symmetries;
#       c. the strongly and weakly active set at ACT;
#       d. every constraint with slack <= 1e-5, 1e-4, 1e-3 treated as active, whatever its multiplier. The true
#          critical cone lies between the subspaces of a and d when constraints in the band are weakly active.
#  5. Verdict. Necessary condition: no eigenvalue below -1e-6 x the largest in a; "inconclusive" if negative
#     eigenvalues in a vanish in d. Sufficient condition: LICQ in a, and b positive definite.
# Everything is in floating point; nothing here is interval-certified.
include(joinpath(@__DIR__, "src", "common.jl"))
using LinearAlgebra, SparseArrays
const MOI = JuMP.MOI

const INST = instance_arg(ARGS[1]); const X = ARGS[2]
X in points_of(INST) || error("no point $X for $INST")
const ACT = parse(Float64, get(ENV, "ACT", "1e-6")); const STRONG = 1e-3

orig = PM.parse_file(pglib_file(INST)); pt = read_point_m(INST, X); js = read_point_json(INST, X)
d, _ = with_start(orig, pt)
pm = PM.instantiate_model(d, ACPPowerModel, PM.build_opf; setting = Dict("output" => Dict("duals" => true)))
m = pm.model
set_optimizer(m, ipopt(polish_options(INST)...))
t = @elapsed optimize!(m)
@printf("%s, point %s: %d buses, %d generators, %d branches\n", INST, X, length(PM.ref(pm, :bus)), length(PM.ref(pm, :gen)), length(PM.ref(pm, :branch)))
@printf("  polish: %s, objective %.4f (published %.4f, %+.1e rel.), %d iterations, %.0f s\n", termination_status(m), objective_value(m),
        js["objective"], objective_value(m) / js["objective"] - 1, MOI.get(m, MOI.BarrierIterations()), t)
abs(objective_value(m) / js["objective"] - 1) < 1e-6 || error("polish left the published point")

bounds(s::MOI.EqualTo) = (s.value, s.value); bounds(s::MOI.LessThan) = (-Inf, s.upper)
bounds(s::MOI.GreaterThan) = (s.lower, Inf); bounds(s::MOI.Interval) = (s.lower, s.upper)

function evaluator(m)
    nlp = MOI.Nonlinear.Model(); rows = ConstraintRef[]
    for (F, S) in list_of_constraint_types(m)
        F <: VariableRef && continue
        for ci in all_constraints(m, F, S); push!(rows, ci); o = constraint_object(ci); MOI.Nonlinear.add_constraint(nlp, o.func, o.set); end
    end
    MOI.Nonlinear.set_objective(nlp, objective_function(m))
    ev = MOI.Nonlinear.Evaluator(nlp, MOI.Nonlinear.SparseReverseMode(), index.(all_variables(m)))
    MOI.initialize(ev, [:Grad, :Jac, :Hess]); return ev, rows
end

"Null-space basis of sparse A (rows may be dependent): Z, rank."
function nullspace_sparse(A::SparseMatrixCSC)
    n = size(A, 2); F = qr(sparse(A'))
    dg = abs.(diag(F.R)); r = count(>(1e-10 * maximum(dg; init = 1.0)), dg)
    k = n - r; E = zeros(n, k); for j in 1:k; E[r+j, j] = 1.0; end
    Zp = F.Q * E; Z = similar(Zp); Z[F.prow, :] = Zp
    return Z, r
end

vname(v) = (s = name(v); isempty(s) ? string(v) : s)
grp(s) = occursin("_pg[", s) ? "pg" : occursin("_qg[", s) ? "qg" : occursin("_vm[", s) ? "vm" : occursin("_va[", s) ? "va" :
         (occursin("_p[", s) || occursin("_q[", s)) ? "flow" : "other"

xs = all_variables(m); n = length(xs); x = value.(xs); col = Dict(v => j for (j, v) in enumerate(xs))
names = vname.(xs); any(==("other"), grp.(names)) && error("unexpected variable: $(names[findfirst(==("other"), grp.(names))])")
t0 = time(); ev, rows = evaluator(m); mr = length(rows)
y = [dual(ci) for ci in rows]
z = zeros(n); lo = fill(-Inf, n); up = fill(Inf, n)
for (j, v) in enumerate(xs)
    has_lower_bound(v) && (lo[j] = lower_bound(v); z[j] += dual(LowerBoundRef(v)))
    has_upper_bound(v) && (up[j] = upper_bound(v); z[j] += dual(UpperBoundRef(v)))
end
for ci in all_constraints(m, VariableRef, MOI.EqualTo{Float64})      # reference-bus angle
    j = col[constraint_object(ci).func]; lo[j] = up[j] = constraint_object(ci).set.value; z[j] += dual(ci)
end
g = zeros(mr); MOI.eval_constraint(ev, g, x)
gf = zeros(n); MOI.eval_objective_gradient(ev, gf, x)
jst = MOI.jacobian_structure(ev); jv = zeros(length(jst)); MOI.eval_constraint_jacobian(ev, jv, x)
J = sparse(first.(jst), last.(jst), jv, mr, n)
hst = MOI.hessian_lagrangian_structure(ev); hv = zeros(length(hst)); MOI.eval_hessian_lagrangian(ev, hv, x, 1.0, -y)
Hl = sparse(first.(hst), last.(hst), hv, n, n); H = Hl + Hl' - spdiagm(diag(Hl))
@printf("  derivatives: %d variables, %d rows (%.0f s)\n", n, mr, time() - t0)
@printf("  stationarity |grad f - J'y - z|_inf = %.2e   (|grad f|_inf = %.2e)\n", norm(gf - J' * y - z, Inf), norm(gf, Inf))
lb = [bounds(constraint_object(ci).set)[1] for ci in rows]; ub = [bounds(constraint_object(ci).set)[2] for ci in rows]
iseq = lb .== ub
slack_r = min.(g .- lb, ub .- g); slack_b = min.(x .- lo, up .- x)
@printf("  max violation: rows %.1e, bounds %.1e\n", max(0, -minimum(slack_r)), max(0, -minimum(slack_b)))
@printf("  activity tolerance ACT = %.0e, strong-multiplier threshold %.0e\n", ACT, STRONG)
act_r = .!iseq .& (slack_r .<= ACT); act_b = slack_b .<= ACT; fixedv = lo .== up
strong_r = act_r .& (abs.(y) .>= STRONG); weak_r = act_r .& .!strong_r
strong_b = act_b .& ((abs.(z) .>= STRONG) .| fixedv); weak_b = act_b .& .!strong_b
@printf("  rows: %d equalities, %d inequalities: %d strongly active, %d weakly active\n", count(iseq), count(.!iseq), count(strong_r), count(weak_r))
@printf("  bounds: %d strongly active (incl. %d fixed), %d weakly active\n", count(strong_b), count(fixedv), count(weak_b))
for i in findall(weak_r)[1:min(end, 10)]; @printf("    weakly active row: %s  slack %.1e  y %.1e\n", first(string(rows[i]), 80), slack_r[i], y[i]); end
for j in findall(weak_b)[1:min(end, 10)]; @printf("    weakly active bound: %s = %.6f  slack %.1e  z %.1e\n", names[j], x[j], slack_b[j], z[j]); end

# ---- eliminate the flow variables along their Ohm's-law rows
isF = [grp(s) == "flow" for s in names]
Fc = findall(isF); Xc = findall(.!isF); posX = zeros(Int, n); posX[Xc] = 1:length(Xc)
Jt = sparse(J'); defrow = zeros(Int, n)
kcl = Set{ConstraintRef}()
for i in keys(PM.ref(pm, :bus)); s = PM.sol(pm, :bus, i); push!(kcl, s[:lam_kcl_r], s[:lam_kcl_i]); end
for r in findall(iseq)
    rows[r] in kcl && continue          # at a leaf bus a KCL row also touches exactly one flow variable
    cols = Jt.rowval[nzrange(Jt, r)]; fc = filter(c -> isF[c], cols)
    (length(fc) == 1 && defrow[fc[1]] == 0) && (defrow[fc[1]] = r)
end
all(>(0), defrow[Fc]) || error("could not identify a definition row for every flow variable")
defs = Set(defrow[Fc])
I1 = Int[]; J1 = Int[]; V1 = Float64[]
for c in Xc; push!(I1, c); push!(J1, posX[c]); push!(V1, 1.0); end
for f in Fc
    r = defrow[f]; cf = J[r, f]
    for k in nzrange(Jt, r)
        c = Jt.rowval[k]; isF[c] && continue
        push!(I1, f); push!(J1, posX[c]); push!(V1, -Jt.nzval[k] / cf)
    end
end
Z1 = sparse(I1, J1, V1, n, length(Xc)); H1 = Z1' * H * Z1
hmax = maximum(abs, nonzeros(H1))
rest = [r for r in 1:mr if !(r in defs)]
pgvar = PM.var(pm, :pg)

qgvar = PM.var(pm, :qg)

# ---- slack / multiplier table for inequality rows and bounds
println("  slack and |multiplier| of inequality rows and (non-fixed) bounds:")
for (nm, sl, mu, msk) in (("rows", slack_r, abs.(y), .!iseq), ("bounds", slack_b, abs.(z), isfinite.(slack_b) .& .!fixedv))
    for (a, b) in ((-Inf, 1e-8), (1e-8, 1e-6), (1e-6, 1e-5), (1e-5, 1e-4), (1e-4, 1e-3))
        I = findall(msk .& (sl .> a) .& (sl .<= b)); isempty(I) && continue
        @printf("    %-6s slack in (%5.0e, %5.0e]: %6d   |multiplier| min %.1e, median %.1e, max %.1e\n", nm, a, b, length(I), minimum(mu[I]), sort(mu[I])[cld(end, 2)], maximum(mu[I]))
    end
end
nband = count(.!iseq .& (slack_r .> ACT) .& (slack_r .<= 1e-3)) + count(.!fixedv .& (slack_b .> ACT) .& (slack_b .<= 1e-3))
@printf("    %d constraints with slack in (ACT, 1e-3] are treated as inactive in a-c\n", nband)

"""
Reduced Hessian on the null space of the constraints active at tolerance `act`. `weak`: include weakly active
constraints; `all_active`: include every constraint with slack <= act whatever its multiplier; `quotient`:
also remove the exact symmetries (same-bus Q moves; same-bus P moves between generators of identical linear cost).
"""
function reduced(; act = ACT, weak = false, all_active = false, quotient = false)
    ar = .!iseq .& (slack_r .<= act); ab = slack_b .<= act
    sr = ar .& (abs.(y) .>= STRONG); sb = ab .& ((abs.(z) .>= STRONG) .| fixedv)
    (weak || all_active) && (sr = ar; sb = ab)
    weak && !all_active && (sr = strong_r .| weak_r; sb = strong_b .| weak_b)
    rsel = [r for r in rest if iseq[r] || sr[r]]
    A = J[rsel, :] * Z1
    fb = [f for f in Fc if sb[f]]                           # active flow bounds become rows in X space
    isempty(fb) || (A = [A; Z1[fb, :]])
    nq = np = 0
    if quotient
        I2 = Int[]; J2 = Int[]; V2 = Float64[]; k2 = 0
        pair(a, b) = (k2 += 1; push!(I2, k2, k2); push!(J2, a, b); push!(V2, 1.0, -1.0))
        for (i, gs) in PM.ref(pm, :bus_gens)
            qx = [posX[col[qgvar[k]]] for k in gs if !sb[col[qgvar[k]]]]
            for a2 in 2:length(qx); pair(qx[1], qx[a2]); nq += 1; end
            groups = Dict{Vector{Float64},Vector{Int}}()
            for k in gs
                sb[col[pgvar[k]]] && continue
                c = Float64.(PM.ref(pm, :gen, k)["cost"]); (length(c) >= 3 && any(!=(0), c[1:end-2])) && continue   # linear cost only
                push!(get!(groups, c, Int[]), posX[col[pgvar[k]]])
            end
            for px in values(groups), a2 in 2:length(px); pair(px[1], px[a2]); np += 1; end
        end
        k2 > 0 && (A = [A; sparse(I2, J2, V2, k2, length(Xc))])
    end
    free = [posX[c] for c in Xc if !sb[c]]
    A = A[:, free]
    t = @elapsed (Z, r) = nullspace_sparse(A)
    res = isempty(Z) ? 0.0 : maximum(abs, A * Z) / maximum(abs, nonzeros(A))
    dep = String[]
    if r < size(A, 1) && !quotient && !all_active
        Fq = qr(sparse(A')); nr = length(rsel)
        dep = [dd <= nr ? first(string(rows[rsel[dd]]), 90) : "bound row #$(dd - nr) (flow bound)" for dd in Fq.pcol[r+1:end]]
    end
    k = size(Z, 2)
    k > 12000 && error("tangent dimension $k too large for a dense eigen-decomposition")
    e = eigen(Symmetric(Z' * (H1[free, free] * Z)))
    λ = e.values; thr = isempty(λ) ? 0.0 : 1e-6 * λ[end]
    return (; free, Z, r, m = size(A, 1), e, t, res, dep, nq, np, nneg = count(λ .< -thr), nzero = count(abs.(λ) .< thr), thr)
end

function report(tag, R; directions = false)
    λ = R.e.values
    @printf("\n  [%s]\n    active rows %d (after flow elimination), free non-flow variables %d, rank %d (LICQ %s), tangent dimension %d  (QR %.0f s, null-space residual %.1e)\n",
            tag, R.m, length(R.free), R.r, R.r == R.m ? "holds" : "FAILS", size(R.Z, 2), R.t, R.res)
    if !isempty(R.dep)
        @printf("    %d dependent active rows, e.g.:\n", length(R.dep)); foreach(d -> println("      ", d), R.dep[1:min(end, 6)])
    end
    isempty(λ) && (println("    tangent space is {0}"); return)
    @printf("    reduced Hessian eigenvalues: min %.4e, 2nd %.4e, 3rd %.4e, max %.4e   (max |H1_ij| %.2e)\n", λ[1], λ[min(2, end)], λ[min(3, end)], λ[end], hmax)
    @printf("    |eigenvalue| < 1e-6·max: %d; negative (< -1e-6·max): %d\n", R.nzero, R.nneg)
    kpos = findfirst(>(R.thr), λ)
    kpos === nothing || @printf("    first positive eigenvalue %.4e (%.2e of max)\n", λ[kpos], λ[kpos] / λ[end])
    directions || return
    N = findall(abs.(λ) .< R.thr)
    if !isempty(N)
        V = R.Z * R.e.vectors[:, N]; gidx = Dict{String,Vector{Int}}(); xn = names[Xc]
        for (jj, p) in enumerate(R.free); push!(get!(gidx, grp(xn[p]), Int[]), jj); end
        for gname in ("pg", "qg", "vm", "va")
            haskey(gidx, gname) && @printf("    near-flat subspace (dim %d): largest singular value of its %-2s block %.2e\n", length(N), gname, opnorm(V[gidx[gname], :]))
        end
    end
    for q in 1:min(5, length(λ))
        λ[q] > 1e-4 * λ[end] && break
        dv = R.Z * R.e.vectors[:, q]; top = sortperm(abs.(dv); rev = true)[1:min(4, end)]
        @printf("    λ=%.3e  direction: %s\n", λ[q], join([@sprintf("%s %+.3f", names[Xc[R.free[j]]], dv[j]) for j in top], ", "))
    end
end

Ra = reduced(); report("a. strongly active at ACT", Ra; directions = true)
Rb = reduced(; quotient = true)
report(@sprintf("b. as a, exact symmetries removed (%d same-bus Q moves, %d same-bus equal-linear-cost P moves)", Rb.nq, Rb.np), Rb; directions = true)
Rc = reduced(; weak = true); report("c. strongly + weakly active at ACT", Rc)
println("\n  [d. every constraint with slack <= tolerance treated as active]")
sens = Tuple{Float64,Int}[]
for a in (1e-5, 1e-4, 1e-3)
    a <= ACT && continue
    R = reduced(; act = a, all_active = true); λ = R.e.values; push!(sens, (a, R.nneg))
    isempty(λ) ? @printf("    slack <= %.0e: tangent space is {0}\n", a) :
        @printf("    slack <= %.0e: tangent dimension %4d, eigenvalues min %.4e, max %.4e; |eigenvalue| < 1e-6·max: %d; negative: %d\n", a, size(R.Z, 2), λ[1], λ[end], R.nzero, R.nneg)
end

println("\n  verdict (floating point, ACT = $(@sprintf("%.0e", ACT))):")
@printf("    first order: stationarity %.1e; LICQ %s on the strongly active set\n", norm(gf - J' * y - z, Inf), Ra.r == Ra.m ? "holds" : "FAILS (multipliers not unique; the tests below use Ipopt's)")
fix = findfirst(s -> s[2] == 0, sens)
if Ra.nneg == 0
    println("    second-order necessary condition: HOLDS to rounding (no eigenvalue below -1e-6·max)")
elseif fix !== nothing
    @printf("    second-order necessary condition: INCONCLUSIVE (%d negative eigenvalue(s), min %.3e; none once constraints with slack <= %.0e are treated as active)\n", Ra.nneg, Ra.e.values[1], sens[fix][1])
else
    @printf("    second-order necessary condition: FAILS (%d negative eigenvalue(s), min %.3e, at every tolerance tried)\n", Ra.nneg, Ra.e.values[1])
end
if Ra.nneg == 0 && Ra.r == Ra.m && Rb.nneg == 0 && Rb.nzero == 0
    println("    second-order sufficient condition: HOLDS up to the exact symmetries (strict local minimum of the quotient)")
else
    @printf("    second-order sufficient condition: NOT ESTABLISHED (%d near-zero eigenvalue(s) remain after removing the exact symmetries%s)\n",
            Rb.nzero, Ra.r == Ra.m ? "" : "; LICQ fails")
end
