using EVTractionDrive
using Test
using DyadInterface: symbolic_container
using SciMLBase: successful_retcode

const EV = EVTractionDrive
include("../scripts/drive_map.jl")

# TEST_GROUP selects "Generated", "Launch", "Cycle", "Limits" or "Map"; the default runs all of them.
const GROUP = get(ENV, "TEST_GROUP", "All")

GROUP in ("All", "Generated") && include("../generated/tests.jl")
GROUP in ("All", "Launch") && include("launch_tests.jl")
GROUP in ("All", "Cycle") && include("cycle_tests.jl")
GROUP in ("All", "Limits") && include("limit_tests.jl")
GROUP in ("All", "Map") && include("map_tests.jl")
