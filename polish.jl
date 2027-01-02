# Rewrite the published point files from an Ipopt re-solve started at the point they currently hold.
#   julia --project=. polish.jl <instance> [point ...]
# Each point is used as the starting values of PowerModels' AC-OPF on the unmodified PGLib instance, solved with
# the polish options and bound_relax_factor 0 (src/common.jl), so the result respects every bound exactly as
# stated in the instance. The solve must end LOCALLY_SOLVED, or ALMOST_LOCALLY_SOLVED (Ipopt's acceptable
# tolerance; the status is recorded in the file), within 1e-6 relative of the objective in the file, otherwise
# the file is left as it is. This is how the files in points/ were last written; it is not how the
# points were found.
include(joinpath(@__DIR__, "src", "common.jl"))

const MAX_REL = 1e-6
gzip_write(f, s) = write(f, transcode(GzipCompressor, Vector{UInt8}(s)))

function polish(inst, X, orig)
    pt = read_point_m(inst, X); js = read_point_json(inst, X)
    d, _ = with_start(orig, pt)
    r = PM.solve_ac_opf(d, ipopt(polish_options(inst)...); setting = Dict("output" => Dict("duals" => true)))
    sol = r["solution"]; st = string(r["termination_status"])
    rel = (r["objective"] - js["objective"]) / abs(js["objective"])
    dp, dv = drift(sol, js["solution"], orig["baseMVA"])
    @printf("%s %s: %s  objective %.4f -> %.4f (%+.1e rel.)  max|Δpg| %.2g MW  max|Δvm| %.2g\n",
            inst, X, st, js["objective"], r["objective"], rel, dp, dv)
    (st in ("LOCALLY_SOLVED", "ALMOST_LOCALLY_SOLVED") && abs(rel) <= MAX_REL) || (println("   NOT WRITTEN"); return false)

    keep(c, fields) = Dict(i => Dict(f => x[f] for f in fields) for (i, x) in sol[c])
    js["solution"] = Dict{String,Any}(k => v for (k, v) in sol if !(v isa AbstractDict))
    js["solution"]["bus"] = keep("bus", ("vm", "va", "lam_kcl_r", "lam_kcl_i"))
    js["solution"]["gen"] = keep("gen", ("pg", "qg", "pg_cost"))
    js["solution"]["branch"] = keep("branch", ("pf", "qf", "pt", "qt"))
    js["objective"] = r["objective"]; js["termination_status"] = st
    js["solver"] = inst in HARD ? "Ipopt warm start, tol 1e-8, mu_init 1e-6, bound_push 1e-8, bound_frac 1e-8, mumps_pivtol 1e-2, mumps_pivtolmax 0.5, bound_relax_factor 0" :
                   "Ipopt warm start, tol 1e-9, mu_init 1e-6, bound_push 1e-8, bound_frac 1e-8, bound_relax_factor 0"
    js["versions"] = Dict("PowerModels" => string(pkgversion(PowerModels)), "JuMP" => string(pkgversion(JuMP)),
                          "Ipopt.jl" => string(pkgversion(Ipopt)), "julia" => string(VERSION))
    for (i, b) in pt["bus"]; haskey(sol["bus"], i) || continue; b["vm"] = sol["bus"][i]["vm"]; b["va"] = sol["bus"][i]["va"]; end
    for (k, g) in pt["gen"]; haskey(sol["gen"], k) || continue; g["pg"] = sol["gen"][k]["pg"]; g["qg"] = sol["gen"][k]["qg"]; end
    io = IOBuffer(); JSON.print(io, js, 1); gzip_write(point_file(inst, X, "json"), take!(io))
    io = IOBuffer(); PM.export_matpower(io, pt); gzip_write(point_file(inst, X, "m"), take!(io))
    return true
end

inst = ARGS[1]; orig = PM.parse_file(pglib_file(inst))
ok = [polish(inst, X, orig) for X in (length(ARGS) > 1 ? ARGS[2:end] : points_of(inst))]
exit(all(ok) ? 0 : 1)
