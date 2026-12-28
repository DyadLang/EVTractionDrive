# `GROUP` selects "Generated", "Launch", "Cycle", "Limits" or "Map". `All` runs every group.
const GROUP = get(ENV, "GROUP", "All")

if GROUP in ("All", "Generated")
    include("test_generated.jl")
end
if GROUP in ("All", "Launch")
    include("test_launch.jl")
end
if GROUP in ("All", "Cycle")
    include("test_cycle.jl")
end
if GROUP in ("All", "Limits")
    include("test_limit.jl")
end
if GROUP in ("All", "Map")
    include("test_map.jl")
end
