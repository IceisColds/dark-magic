-- Hireling level from stored experience.
--
-- Each level costs 100 experience times the level being left. Experience is
-- cumulative and is not spent. Skill points are one per level, including
-- level 1, minus the levels already allocated.

local M = {}

function M.level_for(experience)
    local level = 1
    local remaining = math.max(0, math.floor(experience or 0))
    while level < 99 and remaining >= level * 100 do
        remaining = remaining - level * 100
        level = level + 1
    end
    return level
end

return M
