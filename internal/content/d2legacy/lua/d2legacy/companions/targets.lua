-- Select one hostile the companion is willing to chase.
--
-- combat_target already drops allies, dead units, and other levels. This
-- module only ranks the remaining distances.

local steer = require("engine.steer/v1")

local M = {}

function M.choose(candidates, radius, remembered)
    local rows = {}
    for _, candidate in ipairs(candidates or {}) do
        rows[#rows + 1] = { id = candidate.id, distance = candidate.distance }
    end
    return steer.select_nearest(rows, radius, remembered or "")
end

return M
