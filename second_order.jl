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
#  3. Classify rows and bounds as inactive, weakly active or strongly active (slack <= ACT; strong if
#     |multiplier| >= 1e-3).
#  4. Reduced Hessian of the Lagrangian on the tangent space of the strongly active constraints. The branch
#     flow variables are eliminated first: each Ohm's-law row defines exactly one flow variable, so
#     Z1 = [I; -P^{-1} J_def,X] is sparse and exact. Then Z2 = null(A Z1) by sparse QR, and the eigenvalues of
#     Z2'(Z1' H Z1)Z2 are computed densely. LICQ holds if the active rows (after elimination) have full rank.
#     Repeated with weakly active constraints included, and with all interior generator Q fixed and output
#     swaps between same-bus generators removed (the directions that are exactly flat by construction).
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
set_optimizer(m, ipopt(POLISH...))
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

function reduced(withweak; fixQ = false)
    rsel = [r for r in rest if iseq[r] || strong_r[r] || (withweak && weak_r[r])]
    bsel = strong_b .| (withweak ? weak_b : falses(n))
    A = J[rsel, :] * Z1
    fb = [f for f in Fc if bsel[f]]                         # active flow bounds become rows in X space
    isempty(fb) || (A = [A; Z1[fb, :]])
    if fixQ
        qx = [posX[c] for c in Xc if grp(names[c]) == "qg" && !bsel[c]]
        A = [A; sparse(1:length(qx), qx, ones(length(qx)), length(qx), length(Xc))]
        for (i, gs) in PM.ref(pm, :bus_gens)
            px = [posX[col[pgvar[k]]] for k in gs if !bsel[col[pgvar[k]]]]
            for a2 in 2:length(px); A = [A; sparse([1, 1], [px[1], px[a2]], [1.0, -1.0], 1, length(Xc))]; end
        end
    end
    free = [posX[c] for c in Xc if !bsel[c]]
    A = A[:, free]
    t = @elapsed (Z, r) = nullspace_sparse(A)
    res = isempty(Z) ? 0.0 : maximum(abs, A * Z) / maximum(abs, nonzeros(A))
    @printf("    null-space residual max|A Z| / max|A| = %.1e\n", res)
    if r < size(A, 1) && !fixQ              # with Q fixed, reactive balance rows are dependent by construction
        Fq = qr(sparse(A')); dep = Fq.pcol[r+1:end]; nr = length(rsel)
        @printf("    %d dependent active rows, e.g.:\n", length(dep))
        for dd in dep[1:min(end, 6)]
            dd <= nr ? @printf("      %s\n", first(string(rows[rsel[dd]]), 90)) : @printf("      bound row #%d (flow bound or fixed Q)\n", dd - nr)
        end
    end
    k = size(Z, 2)
    k > 12000 && error("tangent dimension $k too large for a dense eigen-decomposition")
    e = eigen(Symmetric(Z' * (H1[free, free] * Z)))
    return (; free, Z, r, m = size(A, 1), e, t)
end

for (tag, ww) in (("strongly active only (sufficient if positive definite)", false), ("strongly + weakly active", true))
    R = reduced(ww); λ = R.e.values
    @printf("\n  [%s]\n    active rows %d (after flow elimination), free non-flow variables %d, rank %d (LICQ %s), tangent dimension %d  (QR %.0f s)\n",
            tag, R.m, length(R.free), R.r, R.r == R.m ? "holds" : "FAILS", size(R.Z, 2), R.t)
    isempty(λ) && (println("    tangent space is {0}"); continue)
    @printf("    reduced Hessian eigenvalues: min %.4e, 2nd %.4e, 3rd %.4e, max %.4e   (max |H1_ij| %.2e)\n", λ[1], λ[min(2, end)], λ[min(3, end)], λ[end], hmax)
    thr = 1e-6 * λ[end]
    @printf("    |eigenvalue| < 1e-6·max: %d; negative (< -1e-6·max): %d\n", count(abs.(λ) .< thr), count(λ .< -thr))
    ww && continue
    N = findall(abs.(λ) .< thr); kpos = findfirst(>(thr), λ)
    kpos === nothing || @printf("    first positive eigenvalue %.4e (%.2e of max)\n", λ[kpos], λ[kpos] / λ[end])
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
    R3 = reduced(false; fixQ = true); λ3 = R3.e.values
    isempty(λ3) ? println("    with all interior generator Q fixed: tangent space is {0}") :
        @printf("    with all interior generator Q fixed and same-bus pg swaps removed: rank %d of %d (LICQ %s), tangent dimension %d, eigenvalues %s ... max %.4e; negative %d\n",
                R3.r, R3.m, R3.r == R3.m ? "holds" : "FAILS", size(R3.Z, 2), join([@sprintf("%.3e", v) for v in λ3[1:min(5, end)]], ", "), λ3[end], count(λ3 .< -1e-6 * λ3[end]))
end
