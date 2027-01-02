# Crossover certificate (src/certify_kkt.jl) for points of one instance.
#
#   julia --project=. crossover.jl INSTANCE [POINT ...]      e.g.  julia --project=. crossover.jl case13659_pegase__api A
#   A POINT can also be a .m or .m.gz file in the format of points/, to check a point before it is published.
#
# The point is polished as in second_order.jl, moved to the exact active set, and tested for LICQ and negative curvature.
# `mult_tol` decides which active constraints count as weakly active. It is relative to the largest multiplier, so the default 1e-8 is
# too loose where that is huge: multipliers of order 1 then count as zero. 1e-10 is tried when 1e-8 leaves a crossover that did not
# converge or an undecided verdict, and then 1e-7, which case8387_pegase__api needs. The value used is printed.
# case9241_pegase__api has branches of very low impedance and needs the options SHARP (src/certify_kkt.jl); no other instance uses them.
include(joinpath(@__DIR__, "src", "common.jl")); include(joinpath(@__DIR__, "src", "certify_kkt.jl"))
inst = instance_arg(ARGS[1]); pts = length(ARGS) > 1 ? ARGS[2:end] : points_of(inst); orig = PM.parse_file(pglib_file(inst))
const SHARP = (; scaled = true, maxdrop = 3, colshift = true, reg = 1e-12); const CX = inst in HARD ? SHARP : (;)
settled(c) = c.crossover.residual <= 1e-8 && (c.sosc.strong.neg == 0 || c.sosc.all.neg > 0)
function run_point(X)
    pt = read_point(inst, X); pm = PM.instantiate_model(with_start(orig, pt)[1], ACPPowerModel, PM.build_opf); m = pm.model
    set_optimizer(m, ipopt(polish_options(inst)...)); optimize!(m); println("\n#### $inst, point $X: polish $(termination_status(m)), objective $(round(objective_value(m); digits = 4))")
    termination_status(m) in (LOCALLY_SOLVED, ALMOST_LOCALLY_SOLVED) || return "NOT CHECKED, the polish did not converge"
    local v = "NOT CHECKED"
    for mt in (1e-8, 1e-10, 1e-7)
        println("mult_tol $mt")
        try
            c = certify(m; from_jump = true, mult_tol = mt, crossover_options = CX)
            v = "LICQ $(c.licq.strong.rank == c.licq.strong.rows ? "holds" : "fails by $(c.licq.strong.rows - c.licq.strong.rank)"), $(c.sosc.strong.neg) negative, $(c.sosc.strong.flat) flat (mult_tol $mt): $(c.verdict)"
            settled(c) && break
        catch e
            v = "NOT CHECKED at mult_tol $mt: $(first(sprint(showerror, e), 160))"; println(v)
        end
    end
    v
end
R = [X => run_point(X) for X in pts]
println(); for (X, v) in R; println("summary $inst $X: $v"); end
