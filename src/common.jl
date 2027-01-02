# Shared code for the scripts in the repository root.
using PowerModels, JuMP, Ipopt, JSON, SHA, Downloads, CodecZlib, Printf
const PM = PowerModels; PM.silence()

const ROOT = normpath(joinpath(@__DIR__, ".."))
const PGLIB_TAG = "v23.07"
const PGLIB_URL = "https://raw.githubusercontent.com/power-grid-lib/pglib-opf/$PGLIB_TAG"
const CACHE = joinpath(ROOT, "data", "pglib-opf-$PGLIB_TAG")

"Points published for each instance, in order. A is the point at PGLib's reported objective."
const INSTANCES = [
    "case179_goc__sad"   => ["A", "B"],
    "case1888_rte"       => ["A", "B", "C", "D", "E", "F"],
    "case1888_rte__sad"  => ["A", "B", "Aprime", "C", "D", "E", "F"],
    "case13659_pegase__api" => ["A", "Aprime", "A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8", "A9", "A10", "A11", "A12"],
    "case13659_pegase"   => ["A", "A1", "A2", "A3", "A4", "A5"],
    "case13659_pegase__sad" => ["A", "A1", "A2", "A3", "A4", "A5", "A6", "A7"],
    "case8387_pegase"    => ["A", "A1", "A2", "A3", "A4", "A5", "A6"],
    "case8387_pegase__api" => ["A", "Aprime", "A1", "A2", "A3", "A4", "A5", "A6"],
    "case8387_pegase__sad" => ["A", "A1", "A2", "A3", "A4", "A5", "A6"],
    "case9241_pegase"    => ["A", "A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8"],
    "case9241_pegase__api" => ["A", "Aprime", "A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8"],
    "case9241_pegase__sad" => ["A", "A1", "A2", "A3", "A4", "A5", "A6", "A7"],
    "case20758_epigrids" => ["A", "B"],
    "case20758_epigrids__api" => ["A", "B"],
    "case30000_goc"      => ["A", "B", "C", "D", "E"],
    "case30000_goc__sad" => ["A", "B", "C", "D", "E", "F"],
]
points_of(inst) = Dict(INSTANCES)[inst]

pglib_rel(inst) = (occursin("__api", inst) ? "api/" : occursin("__sad", inst) ? "sad/" : "") * "pglib_opf_$inst.m"

function sha256sums()
    d = Dict{String,String}()
    for l in eachline(joinpath(ROOT, "data", "SHA256SUMS")); h, f = split(l); d[f] = h; end
    return d
end

"""
Path to the unmodified PGLib-OPF v23.07 file for `inst`. Uses `\$PGLIB_DIR` (a pglib-opf checkout) if set,
else data/pglib-opf-v23.07/, downloading the file from the PGLib repository at tag v23.07 if needed.
Refuses to continue if the file's SHA-256 differs from data/SHA256SUMS.
"""
function pglib_file(inst)
    rel = pglib_rel(inst)
    f = haskey(ENV, "PGLIB_DIR") ? joinpath(ENV["PGLIB_DIR"], rel) : joinpath(CACHE, rel)
    if !isfile(f)
        haskey(ENV, "PGLIB_DIR") && error("$f not found under PGLIB_DIR")
        mkpath(dirname(f)); println("downloading $PGLIB_URL/$rel"); Downloads.download("$PGLIB_URL/$rel", f)
    end
    want = get(sha256sums(), rel, nothing)
    want === nothing && error("no hash for $rel in data/SHA256SUMS")
    got = bytes2hex(open(sha256, f))
    got == want || error("SHA-256 mismatch for $f:\n  expected $want\n  found    $got\nThis is not the PGLib-OPF $PGLIB_TAG file; refusing to run.")
    return f
end

gunzip_string(f) = String(transcode(GzipDecompressor, read(f)))
point_file(inst, X, ext) = joinpath(ROOT, "points", inst, "$X.$ext.gz")
"The point as a PowerModels network dict (from the MATPOWER file)."
read_point_m(inst, X) = PM.parse_file(IOBuffer(gunzip_string(point_file(inst, X, "m"))); filetype = "m")
"A published point by name, or a point in a .m or .m.gz file."
read_point(inst, X) = isfile(X) ? PM.parse_file(IOBuffer(endswith(X, ".gz") ? gunzip_string(X) : read(X, String)); filetype = "m") : read_point_m(inst, X)
"The point as published PowerModels result (solution, objective, duals)."
read_point_json(inst, X) = JSON.parse(gunzip_string(point_file(inst, X, "json")))

const SKIP = Set(["vm", "va", "pg", "qg", "source_id", "index"])
"Largest difference between two network dicts over every field except the point fields (vm, va, pg, qg)."
function data_diff(a, b)
    worst, where = 0.0, ""
    # loads and shunts: MATPOWER export folds them into bus Pd/Qd and Gs/Bs, so compare per-bus totals
    for (comp, bk, x, y) in (("shunt", "shunt_bus", "gs", "bs"), ("load", "load_bus", "pd", "qd"))
        tot(d) = (t = Dict{Int,ComplexF64}(); for s in values(d[comp]); t[s[bk]] = get(t, s[bk], 0im) + s[x] + im * s[y]; end; t)
        ta, tb = tot(a), tot(b)
        for i in union(keys(ta), keys(tb))
            d = abs(get(ta, i, 0im) - get(tb, i, 0im)); d > worst && (worst = d; where = "$comp total at bus $i")
        end
    end
    for comp in ("bus", "gen", "branch", "storage", "dcline")
        A, B = get(a, comp, Dict()), get(b, comp, Dict())
        keys(A) == keys(B) || return (Inf, "$comp ids differ")
        for (i, x) in A, (f, v) in x
            f in SKIP && continue
            w = get(B[i], f, missing)
            d = v isa Number && w isa Number ? abs(v - w) :
                v isa AbstractVector && w isa AbstractVector ? (length(v) == length(w) ? maximum(abs.(v .- w); init = 0.0) : Inf) :
                isequal(v, w) ? 0.0 : Inf
            d > worst && (worst = d; where = "$comp $i $f")
        end
    end
    return worst, where
end

"Copy of the PGLib network `orig` with the point `pt` (a network dict) as starting values."
function with_start(orig, pt)
    d = deepcopy(orig); fl = PM.calc_branch_flow_ac(pt)["branch"]
    for (i, b) in d["bus"]; b["vm_start"] = pt["bus"][i]["vm"]; b["va_start"] = pt["bus"][i]["va"]; end
    for (k, g) in d["gen"]; g["pg_start"] = pt["gen"][k]["pg"]; g["qg_start"] = pt["gen"][k]["qg"]; end
    for (l, b) in d["branch"]
        haskey(fl, l) || continue
        b["pf_start"], b["qf_start"], b["pt_start"], b["qt_start"] = fl[l]["pf"], fl[l]["qf"], fl[l]["pt"], fl[l]["qt"]
    end
    return d, fl
end

const POLISH = ["tol" => 1e-9, "mu_init" => 1e-6, "bound_push" => 1e-8, "bound_frac" => 1e-8]
"Instances on which Ipopt's linear solver is not accurate enough by default. With stricter pivoting it converges to `tol` 1e-8, and stalls at about 4e-9."
const HARD = ["case9241_pegase__api"]
const PIVOT = ["mumps_pivtol" => 1e-2, "mumps_pivtolmax" => 0.5]
polish_options(inst) = inst in HARD ? [POLISH[2:end]; "tol" => 1e-8; PIVOT] : POLISH
ipopt(opts...) = optimizer_with_attributes(Ipopt.Optimizer, "print_level" => 0, "sb" => "yes", "max_iter" => 3000,
                                               "bound_relax_factor" => 0.0, opts...)

"Max |Δpg| (MW) and max |Δvm| (pu) between a PowerModels solution and a point."
function drift(sol, pt, base)
    dp = maximum(abs(sol["gen"][k]["pg"] - pt["gen"][k]["pg"]) for k in keys(sol["gen"])) * base
    dv = maximum(abs(sol["bus"][i]["vm"] - pt["bus"][i]["vm"]) for i in keys(sol["bus"]))
    return dp, dv
end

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

instance_arg(a) = (a in first.(INSTANCES)) ? a : error("unknown instance $a; choose from $(join(first.(INSTANCES), ", "))")
