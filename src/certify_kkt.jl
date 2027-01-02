# certify_kkt.jl: is a KKT point of a JuMP model a strict local minimum?
#
#   include("scripts/certify_kkt.jl")
#   rep = certify(model)                       # MadNLP solves the model from its start values
#   rep = certify(model; x, y, zl, zu)         # a point in MadNLP's convention and in NLPModels order
#   rep = certify(model; from_jump = true)     # read value() and dual() from a JuMP model already solved
#
# Steps
#   1. The point. The JuMP model is converted to an NLPModel with NLPModelsJuMP.
#   2. Crossover. Guess the active set from the slack/multiplier ratio (clear cases only), then solve the KKT
#      equations of that active set by safeguarded Newton (MUMPS), add violated constraints and drop wrong-sign
#      multipliers, until the point is a KKT point to rounding. Constraints at zero slack with a zero multiplier
#      are weakly active.
#   3. LICQ. Rank of the active Jacobian (active bounds eliminated, rows scaled) by sparse QR.
#      Rows that are independent by less than curv_rank_tol (1e-7) are reported and left out of step 4: rounding
#      decides whether the factorization counts them, which gave counts of -1. Leaving a row out can only enlarge
#      the space that is searched for negative curvature.
#   4. SOSC. With J of full row rank r on the free variables, the number of eigenvalues of the reduced Hessian
#      below s equals neg(K(s)) − r, K(s) = [H − sI  Jᵀ; J  0]. Two MUMPS factorizations, at s = ∓τ, count
#      the negative, near-flat and positive directions without a null-space basis. Shift-invert Arpack on K
#      gives the eigenpairs nearest zero. Done on the tangent space of the strongly active constraints
#      (positive definite ⇒ SOSC) and with the weakly active ones added (negative curvature ⇒ no SOSC).
#
# Conventions (checked against MadNLP 0.12, NLPModelsJuMP 0.15, JuMP 1.32 on min and max test models)
#   Inside this file everything refers to min φ = σ f, σ = +1 for Min and −1 for Max:
#       ∇φ + Jᵀy − zl + zu = 0,   zl, zu ≥ 0,   y_i ≥ 0 at an upper bound, y_i ≤ 0 at a lower bound,
#       ∇²L = σ ∇²f + Σ y_i ∇²c_i = hess(nlp, x, y; obj_weight = σ)   (NLPModels stores the lower triangle).
#   Bound multipliers are kept as one vector w = zu − zl, signed like y.
#   - NLPModels' obj/grad/hess return f as written; nlp.meta.minimize holds the sense.
#   - madnlp(nlp) returns (y, zl, zu) in this convention for Min, and (−y, −zl, −zu) for Max.
#   - JuMP, for either sense: dual(con) = −y_i, and the dual of a variable bound or fix is zl − zu.
#   - MathOptNLPModel rows: affine rows (by constraint type), then quadratic, then nonlinear rows.
#     Columns follow all_variables(model). nlp_rows() checks this row order on two random points.
using JuMP, NLPModels, NLPModelsJuMP, MadNLP, Arpack, SparseArrays, LinearAlgebra, Printf, Random
const MC = MadNLP.MadCore

# ------------------------------------------------------------------------------------------- the model and the point
"JuMP constraint of each NLPModels row, in MathOptNLPModel's row order (checked on random points)."
function nlp_rows(model, nlp; nsample = 2000)
    num_nonlinear_constraints(model) == 0 || error("legacy @NL constraints are not supported")
    b = backend(model)
    types = MOI.get(b, MOI.ListOfConstraintTypesPresent())
    kinds = (MOI.ScalarAffineFunction{Float64}, MOI.ScalarQuadraticFunction{Float64}, MOI.ScalarNonlinearFunction)
    for (F, S) in types
        F == MOI.VariableIndex || F in kinds || error("constraints $F-in-$S are not supported")
    end
    rows = [constraint_ref_with_index(model, ci) for K in kinds for (F, S) in types if F == K
            for ci in MOI.get(b, MOI.ListOfConstraintIndices{F, S}())]
    length(rows) == get_ncon(nlp) || error("found $(length(rows)) rows, the NLPModel has $(get_ncon(nlp))")
    # Compare differences at two points, so that constants moved into the bounds cancel.
    vars = all_variables(model); col = Dict(v => j for (j, v) in enumerate(vars))
    rng = MersenneTwister(1); x1 = 0.9 .+ 0.2rand(rng, length(vars)); x2 = 0.9 .+ 0.2rand(rng, length(vars))
    d = cons(nlp, x1) .- cons(nlp, x2)
    for i in (isempty(rows) ? Int[] : unique(rand(rng, 1:length(rows), min(nsample, length(rows)))))
        dj = value(v -> x1[col[v]], rows[i]) - value(v -> x2[col[v]], rows[i])
        abs(dj - d[i]) <= 1e-8 * (1 + abs(dj)) || error("row $i is not $(name(rows[i])): the row order guess is wrong")
    end
    return rows
end

"Primal point and multipliers (y, w = zu − zl) in this file's convention; `nothing` multipliers if not given."
function get_point(model, nlp, rows, σ; x, y, zl, zu, from_jump, madnlp_options)
    n = get_nvar(nlp)
    if from_jump
        vars = all_variables(model); col = Dict(v => j for (j, v) in enumerate(vars))
        w = zeros(n)
        for S in (MOI.GreaterThan{Float64}, MOI.LessThan{Float64}, MOI.EqualTo{Float64}, MOI.Interval{Float64})
            for c in all_constraints(model, VariableRef, S)
                w[col[constraint_object(c).func]] -= dual(c)
            end
        end
        return value.(vars), -dual.(rows), w, "JuMP ($(termination_status(model)))"
    end
    src = "given"
    if x === nothing
        r = madnlp(nlp; tol = 1e-10, bound_relax_factor = 0.0, print_level = MadNLP.ERROR, madnlp_options...)
        x, y, zl, zu = r.solution, r.multipliers, r.multipliers_L, r.multipliers_U
        src = "MadNLP ($(r.status), $(r.iter) iterations)"
    end
    y === nothing && return x, nothing, nothing, src
    zl = something(zl, zeros(n)); zu = something(zu, zeros(n))
    return x, σ .* y, σ .* (zu .- zl), src
end

# ------------------------------------------------------------------------------------------- derivatives
jacobian(nlp, x) = sparse(jac_structure(nlp)..., jac_coord(nlp, x), get_ncon(nlp), get_nvar(nlp))
"Lower triangle of the Hessian of the Lagrangian of min σf."
hessian_lower(nlp, x, y, σ) = sparse(hess_structure(nlp)..., hess_coord(nlp, x, y; obj_weight = σ), get_nvar(nlp), get_nvar(nlp))
"Gradient of the Lagrangian without the bound terms: ∇φ + Jᵀy (so w = −this on active bounds)."
lagrangian_grad(nlp, x, y, σ) = σ .* grad(nlp, x) .+ jtprod(nlp, x, y)

"Relative stationarity, absolute feasibility and complementarity of (x, y, w)."
function kkt_residuals(nlp, σ, x, y, w)
    c = cons(nlp, x); m = nlp.meta
    g = σ .* grad(nlp, x)
    stat = norm(g .+ jtprod(nlp, x, y) .+ w, Inf) / max(1, norm(g, Inf))
    feas = maximum(max.(m.lcon .- c, c .- m.ucon, 0); init = 0.0)
    feas = max(feas, maximum(max.(m.lvar .- x, x .- m.uvar, 0); init = 0.0))
    comp(v, lo, up, mu) = mu > 0 ? mu * (up - v) : mu < 0 ? -mu * (v - lo) : 0.0
    compl = max(maximum(comp.(c, m.lcon, m.ucon, y); init = 0.0), maximum(comp.(x, m.lvar, m.uvar, w); init = 0.0))
    return (stationarity = stat, feasibility = feas, complementarity = compl)
end

# ------------------------------------------------------------------------------------------- linear algebra
const MUMPS_OPT = let o = MC.default_options(MC.MumpsSolver); o.mumps_pivtol = 1e-2; o end   # stable pivots: inertia

"Lower triangle of [H − sI  Jᵀ; J  −δI] as MUMPS wants it (Hl is lower triangular)."
function kkt_lower(Hl, J; shift = 0.0, dual_reg = 0.0)
    n, m = size(Hl, 1), size(J, 1)
    K = [Hl - shift * I spzeros(n, m); J -dual_reg * sparse(I, m, m)]
    return SparseMatrixCSC{Float64, Int32}(tril(K))
end

function factorize(K)
    S = MC.create_linear_solver(MC.MumpsSolver, K; opt = deepcopy(MUMPS_OPT))
    MC.factorize!(S)
    return S
end

"""
A symmetric operator v ↦ f(v) on ℝⁿ, in the form Arpack's `eigs` takes (an AbstractMatrix with `mul!`). The
operators below are products with projectors and KKT solves, never formed as matrices.
"""
struct SymOperator{F} <: AbstractMatrix{Float64}
    f::F
    n::Int
end
Base.size(A::SymOperator) = (A.n, A.n)
Base.getindex(A::SymOperator, i::Int, j::Int) = A.f(Float64.(1:A.n .== j))[i]
LinearAlgebra.issymmetric(::SymOperator) = true
LinearAlgebra.mul!(y::AbstractVector{Float64}, A::SymOperator, x::AbstractVector{Float64}) = (y .= A.f(x); y)

"""
`nev` eigenpairs of the symmetric operator f on ℝⁿ with the largest magnitude.
Arpack for large n; a dense eigensolve below n = 50, where Arpack's Krylov space does not fit.
"""
function eigpairs(f, n, nev; v0, tol = 1e-10)
    A = SymOperator(f, n)
    if n <= 50
        e = eigen(Symmetric(reduce(hcat, [f(Float64.(1:n .== j)) for j in 1:n])))
        idx = sortperm(abs.(e.values); rev = true)[1:nev]
        return e.values[idx], e.vectors[:, idx]
    end
    λ, V = eigs(A; nev, which = :LM, v0, tol, maxiter = 1000)
    return λ, V
end

"Primal part u of the solution of K [u; v] = [b; 0], for K = [H − sI  Jᵀ; J  0] factorized in S (so J u = 0)."
function kkt_solve(S, b, m)
    MC.is_factorized(S) || error("singular KKT matrix")
    rhs = [b; zeros(m)]
    MC.solve_linear_system!(S, rhs)
    return rhs[1:length(b)]
end

# ------------------------------------------------------------------------------------------- crossover
# Status of a row or a variable: 0 inactive, −1 at its lower bound, +1 at its upper bound, 2 equality / fixed.
"Is v at the (finite) bound b, within a relative tolerance?"
at(v, b, tol) = isfinite(b) && abs(v - b) <= tol * (1 + abs(b))
"""
Initial guess: active only if the slack is clearly below its multiplier (slack ≤ ratio·|mu|). Ambiguous pairs,
slack ≈ multiplier ≈ √μ at an interior-point solution, start inactive: if they are active, Newton violates them
and the next round adds them. Guessing them active can pin a variable that the equations determine (e.g. the
voltage of a radial bus), which makes the equations inconsistent. Without multipliers: primal test only.
"""
function guess_status(v, lo, up, mu; ratio = 1e-2)
    lo == up && return 2
    mu === nothing && return at(v, up, 1e-6) ? 1 : at(v, lo, 1e-6) ? -1 : 0
    mu > 0 && up - v <= ratio * mu && return 1
    mu < 0 && v - lo <= -ratio * mu && return -1
    return 0
end
target(s, lo, up) = s == -1 ? lo : up

"Relative residual of the KKT equations of an active set: ∇φ + Jᵀy = 0 on the free columns F, c_A(x) = b."
function eqp_residual(nlp, σ, x, y, A, F, b)
    g = lagrangian_grad(nlp, x, y, σ); c = cons(nlp, x)
    res = max(norm(g[F], Inf) / max(1, norm(grad(nlp, x), Inf)), norm(c[A] .- b, Inf) / max(1, norm(b, Inf)))
    return res, g, c
end

"""
Newton on the KKT equations of an active set, in place on (x, y). Each step solves [H + δₚI  Jᵀ; J  −δ_dI] and is
kept only if it lowers the residual; otherwise both shifts grow ×100 (Levenberg–Marquardt). Without this, a flat
or dependent direction would move by residual/δ. The shifts do not change the solution of the equations.
δₚ starts at reg·‖H‖∞ and δ_d at reg: rows keep their own units.
"""
function newton!(nlp, σ, x, y, A, F, b; tol, maxit, reg, colshift = false)
    nF = length(F)
    res, g, c = eqp_residual(nlp, σ, x, y, A, F, b)
    k = 0
    while k < maxit && res > tol
        Hl = hessian_lower(nlp, x, y, σ)[F, F]; JA = jacobian(nlp, x)[A, F]
        hs = max(1, norm(Hl, Inf)); δ = reg
        hv = colshift ? max.(1, vec(maximum(abs, Hl + Hl'; dims = 1))) : fill(hs, nF)
        while true
            S = factorize(kkt_lower(Hl + spdiagm(δ .* hv), JA; dual_reg = δ))
            d = [-g[F]; b .- c[A]]
            if MC.is_factorized(S)
                MC.solve_linear_system!(S, d)
                xt = copy(x); yt = copy(y); xt[F] .+= d[1:nF]; yt[A] .+= d[nF+1:end]
                rt, gt, ct = eqp_residual(nlp, σ, xt, yt, A, F, b)
                if rt < 0.9res
                    x .= xt; y .= yt; res, g, c = rt, gt, ct; k += 1
                    break
                end
            end
            δ *= 100
            δ > 1e10 * reg && return res, k         # no step lowers the residual: rounding level reached
        end
    end
    return res, k
end

"""
Newton on the KKT equations of a fixed active set, then add violated constraints and drop active ones whose
multiplier has the wrong sign, until nothing changes. A constraint that is dropped and later added again is
degenerate (weakly active, its multiplier flips sign at rounding level): it is then kept active for good.
Options for networks with branches of very low impedance, off by default. `scaled`: put the ratio slack/|mu| of the first guess in the units of the
constraint. Without it a voltage 1e-5 pu from its limit can be guessed active where that is 0.03 pu of flow, and the equations then contradict each
other. `maxdrop`: freeze a constraint only when it comes back after being dropped that many times. `colshift`: scale the primal shift per variable.
Returns the point, its multipliers, the status vectors and whether the active set settled.
"""
function crossover(nlp, σ, x, y, w; feas_tol = 1e-10, mult_tol = 1e-8, newton_tol = 1e-12, reg = 1e-10,
                   maxround = 30, maxnewton = 15, verbose = true, ratio = 1e-2, scaled = false, maxdrop = 1, colshift = false)
    m = nlp.meta; nc = get_ncon(nlp)
    x = copy(x)
    # The ratio slack/|mu| has units. In units of a constraint whose gradient has entries of size s, a variable's slack counts s-fold
    # and its multiplier 1/s-fold; for a row it is the other way round.
    J0 = jacobian(nlp, x); sc = ones(length(x)); sr = zeros(nc); rv = rowvals(J0); nz = nonzeros(J0)
    for j in eachindex(x), k in nzrange(J0, j); sc[j] = max(sc[j], abs(nz[k])); sr[rv[k]] = max(sr[rv[k]], abs(nz[k])); end
    qr_, qc = scaled ? (ratio .* max.(sr, 1) .^ 2, ratio ./ sc .^ 2) : (fill(ratio, nc), fill(ratio, length(x)))
    c0 = cons(nlp, x); srow = Int8[guess_status(c0[i], m.lcon[i], m.ucon[i], y === nothing ? nothing : y[i]; ratio = qr_[i]) for i in 1:nc]
    svar = Int8[guess_status(x[j], m.lvar[j], m.uvar[j], w === nothing ? nothing : w[j]; ratio = qc[j]) for j in eachindex(x)]
    y = y === nothing ? zeros(nc) : copy(y)
    ftol(b) = feas_tol * (1 + abs(b))
    drow, dvar = zeros(Int, nc), zeros(Int, length(x))   # times dropped
    frow, fvar = falses(nc), falses(length(x))          # frozen active
    res = Inf; round = 0; w = zeros(length(x))
    for outer round in 1:maxround
        A = findall(!=(0), srow); F = findall(==(0), svar)
        for j in findall(!=(0), svar); x[j] = target(svar[j], m.lvar[j], m.uvar[j]); end
        y[srow .== 0] .= 0
        b = target.(srow[A], m.lcon[A], m.ucon[A])
        res, it = newton!(nlp, σ, x, y, A, F, b; tol = newton_tol, maxit = maxnewton, reg, colshift)
        w = zeros(length(x)); act = svar .!= 0
        w[act] .= .-lagrangian_grad(nlp, x, y, σ)[act]
        # Add violated constraints and bounds; drop active ones with a wrong-sign multiplier.
        c = cons(nlp, x); ms = mult_tol * max(1, norm(y, Inf), norm(w, Inf))
        nadd = ndrop = 0
        for (s, v, lo, up, mu, dropped, frozen) in ((srow, c, m.lcon, m.ucon, y, drow, frow),
                                                    (svar, x, m.lvar, m.uvar, w, dvar, fvar)), i in eachindex(s)
            if s[i] == 0 && (v[i] < lo[i] - ftol(lo[i]) || v[i] > up[i] + ftol(up[i]))
                s[i] = v[i] < lo[i] ? -1 : 1; nadd += 1
                frozen[i] = dropped[i] >= maxdrop
            elseif !frozen[i] && ((s[i] == 1 && mu[i] < -ms) || (s[i] == -1 && mu[i] > ms))
                s[i] = 0; ndrop += 1; dropped[i] += 1
            end
        end
        verbose && @printf("  crossover round %d: %d active rows, %d active bounds, %d Newton steps, residual %.1e; +%d −%d\n",
                           round, length(A), count(!=(0), svar), it, res, nadd, ndrop)
        nadd + ndrop == 0 && break
        round == maxround && @warn "crossover: the active set did not settle in $maxround rounds"
    end
    nf = count(frow) + count(fvar)
    nf > 0 && verbose && @printf("  %d degenerate constraints kept active (wrong-sign multiplier at most %.1e)\n", nf,
                                 maximum(abs.(vcat(y[frow], w[fvar])); init = 0.0))
    return (x = x, y = y, w = w, srow = srow, svar = svar, residual = res, rounds = round, frozen = nf)
end

"Rows and bounds at zero slack (status ≠ 0, including inactive ones within feas_tol) and which are weak."
function classify(nlp, cx; feas_tol = 1e-10, mult_tol = 1e-8)
    m = nlp.meta; c = cons(nlp, cx.x)
    ms = mult_tol * max(1, norm(cx.y, Inf), norm(cx.w, Inf))
    function side(s, v, lo, up)
        s != 0 && return s
        at(v, up, feas_tol) && return Int8(1)
        at(v, lo, feas_tol) && return Int8(-1)
        return Int8(0)
    end
    arow = side.(cx.srow, c, m.lcon, m.ucon); avar = side.(cx.svar, cx.x, m.lvar, m.uvar)
    wrow = (arow .== 1 .|| arow .== -1) .& (abs.(cx.y) .<= ms)
    wvar = (avar .== 1 .|| avar .== -1) .& (abs.(cx.w) .<= ms)
    return (arow = arow, avar = avar, weak_row = wrow, weak_var = wvar)
end

# ------------------------------------------------------------------------------------------- LICQ and SOSC
"Rank of the rows R of J on the columns F (rows scaled to unit norm) by sparse QR; dependent rows of R."
function licq(J, R, F; rank_tol = 1e-10)
    isempty(R) && return (rank = 0, rows = 0, indep = R, dep = Int[])
    JR = J[R, F]
    s = vec(sqrt.(sum(abs2, JR; dims = 2)))                     # row norms
    JR = Diagonal(1 ./ max.(s, eps())) * JR
    Q = qr(sparse(JR'); tol = rank_tol)
    r = rank(Q)
    return (rank = r, rows = length(R), indep = sort(R[Q.pcol[1:r]]), dep = sort(R[Q.pcol[r+1:end]]))
end

"""
Curvature of the Lagrangian on null(J[R, F]) (R independent rows): counts of negative, near-flat and positive
eigenvalues from the inertia of K(∓τ), τ = flat_tol·max|λ|, and `nev` eigenpairs: the most negative ones if
there is negative curvature, otherwise those nearest zero.
"""
function sosc(Hl, J, R, F; flat_tol = 1e-6, nev = 6, names = nothing, rng = MersenneTwister(2))
    nF, r = length(F), length(R); dim = nF - r
    dim <= 0 && return (dim = 0, neg = 0, flat = 0, pos = 0, λmin = NaN, λabs = NaN, τ = NaN, eig = [])
    HFl = Hl[F, F]; HF = HFl + HFl' - Diagonal(diag(HFl)); JRF = J[R, F]
    P = factorize(kkt_lower(sparse(1.0I, nF, nF), JRF))          # projector onto null(J)
    proj(v) = kkt_solve(P, v, r)
    x0 = proj(randn(rng, nF))
    # Largest |eigenvalue| of the reduced Hessian, a scale only (range(Jᵀ) is mapped to 0).
    λabs = abs(eigpairs(v -> proj(HF * proj(v)), nF, 1; v0 = x0, tol = 1e-6)[1][1])
    τ = flat_tol * λabs
    # Inertia: number of eigenvalues of the reduced Hessian below s = neg(K(s)) − r.
    below(S) = MC.inertia(S)[3] - r
    Sm = factorize(kkt_lower(HFl, JRF; shift = -τ)); Sp = factorize(kkt_lower(HFl, JRF; shift = τ))
    (MC.is_factorized(Sm) && MC.is_factorized(Sp)) || error("K(±τ) is singular: an eigenvalue sits at ±τ exactly")
    below_m = below(Sm); below_p = below(Sp)
    # The count is meaningless if the factorization does not see r independent rows (see step 3).
    below_m >= 0 && below(factorize(kkt_lower(sparse(1.0I, nF, nF), JRF))) == 0 ||
        error("eigenvalue count unreliable (below −τ: $below_m): the active rows are too close to dependent; raise curv_rank_tol")
    # Eigenpairs nearest a shift s by shift-invert: u ↦ (Zᵀ(H − sI)Z)⁻¹ on null(J), eigenvalue θ ↦ λ = s + 1/θ.
    # Without negative curvature s = −τ: the directions nearest zero, the first of which gives λmin. With it,
    # s is doubled until no eigenvalue lies below it: the most negative directions. (Plain Lanczos for λmin
    # would have to separate the near-flat cluster from the rest, a gap of ~1e-5 of the spectrum on OPF.)
    s, Ss = -τ, Sm
    while below(Ss) > 0 && s > -4λabs
        s *= 2; Ss = factorize(kkt_lower(HFl, JRF; shift = s))
    end
    θ, U = eigpairs(v -> kkt_solve(Ss, v, r), nF, min(max(nev, 1), dim); v0 = x0)
    eig = []
    for (t, u) in zip(θ, eachcol(U))
        top = sortperm(abs.(u); rev = true)[1:min(4, nF)]
        what = names === nothing ? string.(F[top]) : names[F[top]]
        push!(eig, (λ = s + 1 / t, top = join([@sprintf("%s %+.3f", what[k], u[top[k]] / norm(u)) for k in eachindex(top)], ", ")))
    end
    sort!(eig; by = e -> e.λ)
    λmin = eig[1].λ
    eig = eig[1:min(nev, end)]
    return (dim = dim, neg = below_m, flat = below_p - below_m, pos = dim - below_p, λmin = λmin, λabs = λabs, τ = τ, eig = eig)
end

# ------------------------------------------------------------------------------------------- driver
function certify(model::JuMP.Model; x = nothing, y = nothing, zl = nothing, zu = nothing, from_jump = false,
                 madnlp_options = (;), feas_tol = 1e-10, mult_tol = 1e-8, rank_tol = 1e-10, curv_rank_tol = 1e-7, flat_tol = 1e-6, nev = 6, crossover_options = (;))
    t0 = time()
    nlp = MathOptNLPModel(model); σ = nlp.meta.minimize ? 1.0 : -1.0
    rows = nlp_rows(model, nlp)
    rname(i) = (s = name(rows[i]); isempty(s) ? "row $i: " * first(replace(string(rows[i]), r"\s+" => " "), 70) : s)
    vname = name.(all_variables(model))
    @printf("== %d variables, %d constraints (%s)\n", get_nvar(nlp), get_ncon(nlp), nlp.meta.minimize ? "min" : "max")

    x, y, w, src = get_point(model, nlp, rows, σ; x, y, zl, zu, from_jump, madnlp_options)
    println("1. point from $src")
    if y !== nothing
        r = kkt_residuals(nlp, σ, x, y, w)
        @printf("   KKT residuals: stationarity %.1e (relative), feasibility %.1e, complementarity %.1e\n", r...)
    end

    println("2. crossover")
    cx = crossover(nlp, σ, x, y, w; feas_tol, mult_tol, crossover_options...)
    cl = classify(nlp, cx; feas_tol, mult_tol)
    r = kkt_residuals(nlp, σ, cx.x, cx.y, cx.w)
    @printf("   KKT residuals: stationarity %.1e, feasibility %.1e, complementarity %.1e; max |Δx| %.1e\n", r..., norm(cx.x - x, Inf))
    ok = cx.residual <= 1e-8
    ok || @printf("   WARNING: Newton on the final active set stopped at residual %.1e: not a KKT point to rounding\n", cx.residual)
    strong_row = findall((cl.arow .!= 0) .& .!cl.weak_row); all_row = findall(cl.arow .!= 0)
    free_strong = findall((cl.avar .== 0) .| cl.weak_var); free_all = findall(cl.avar .== 0)
    @printf("   active rows: %d equalities, %d strongly and %d weakly active inequalities\n",
            count(cl.arow .== 2), count(abs.(cl.arow) .== 1) - count(cl.weak_row), count(cl.weak_row))
    @printf("   active bounds: %d fixed, %d strongly and %d weakly active\n",
            count(cl.avar .== 2), count(abs.(cl.avar) .== 1) - count(cl.weak_var), count(cl.weak_var))
    for i in findall(cl.weak_row)[1:min(end, 8)]; @printf("     weakly active row %s, y %.1e\n", rname(i), cx.y[i]); end
    for j in findall(cl.weak_var)[1:min(end, 8)]; @printf("     weakly active bound %s, w %.1e\n", vname[j], cx.w[j]); end

    println("3. LICQ (active bounds eliminated, rows scaled)")
    J = jacobian(nlp, cx.x)
    L1 = licq(J, strong_row, free_strong; rank_tol); L2 = licq(J, all_row, free_all; rank_tol)
    for (lab, L) in (("strongly active", L1), ("all active", L2))
        @printf("   %-16s rank %d of %d rows: LICQ %s\n", lab, L.rank, L.rows, L.rank == L.rows ? "holds" : "FAILS")
        for i in L.dep[1:min(end, 6)]; println("     dependent: ", rname(i)); end
    end

    println("4. second-order conditions (eigenvalues of the reduced Hessian, Euclidean metric on the free variables)")
    Hl = hessian_lower(nlp, cx.x, cx.y, σ)
    C1 = licq(J, strong_row, free_strong; rank_tol = curv_rank_tol); C2 = licq(J, all_row, free_all; rank_tol = curv_rank_tol)
    (C1.rank < L1.rank || C2.rank < L2.rank) &&
        @printf("   left out as nearly dependent (independent by less than %.0e): %d strongly active rows, %d of all active\n", curv_rank_tol, L1.rank - C1.rank, L2.rank - C2.rank)
    S1 = sosc(Hl, J, C1.indep, free_strong; flat_tol, nev, names = vname)
    S2 = sosc(Hl, J, C2.indep, free_all; flat_tol, nev = 0)
    for (lab, S) in (("strongly active", S1), ("all active", S2))
        @printf("   %-16s tangent dim %d: %d negative, %d near-flat (|λ| < %.1e), %d positive; λmin %.3e, max|λ| %.3e\n",
                lab, S.dim, S.neg, S.flat, S.τ, S.pos, S.λmin, S.λabs)
    end
    for e in S1.eig; @printf("     λ = %+.3e  %s\n", e.λ, e.top); end

    unique_y = L1.rank == L1.rows ? "" : " (LICQ fails: the multiplier is not unique, this one is MadNLP's/the input's)"
    verdict = S1.neg == 0 && S1.flat == 0 ? "SOSC holds: strict local minimum" * unique_y :
              S2.neg > 0 ? (L2.rank == L2.rows ? "not a local minimum: negative curvature on the critical cone" :
                                                 "negative curvature on the critical cone for this multiplier" * unique_y) :
              S1.neg == 0 ? "no negative curvature; strict apart from $(S1.flat) near-flat directions" * unique_y :
              "undecided: negative curvature only along weakly active constraints"
    ok || (verdict = "UNRELIABLE, the crossover did not converge: " * verdict)
    @printf("=> %s  (%.0f s)\n", verdict, time() - t0)
    return (nlp = nlp, x = cx.x, y = cx.y, w = cx.w, crossover = cx, active = cl, licq = (strong = L1, all = L2),
            nearly_dependent = (strong = L1.rank - C1.rank, all = L2.rank - C2.rank), sosc = (strong = S1, all = S2), verdict = verdict)
end
