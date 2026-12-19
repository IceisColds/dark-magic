-- Choose a velocity toward an owner or a hostile.
--
-- The engine's velocity integrator is what actually changes position, and it
-- rejects a step that would cross blocked collision. When the active level
-- exposes find_path, the next corner becomes the steering goal so the
-- companion does not walk straight into a wall. Headless sessions have no
-- map, so the same call falls back to a straight line.

local collision = require("d2legacy.gameplay.collision")
local steer = require("engine.steer/v1")

local M = {}

local function next_corner(level_id, from_x, from_y, goal_x, goal_y, radius, stop_distance)
    local map = collision.for_level(level_id)
    if (type(map) ~= "table" and type(map) ~= "userdata") or type(map.find_path) ~= "function" then
        return nil
    end
    local ok, path, err = pcall(map.find_path, map, from_x, from_y, goal_x, goal_y, radius or 0, stop_distance or 0)
    if not ok or err ~= nil or type(path) ~= "table" or type(path[2]) ~= "table" then
        return nil
    end
    if type(path[2].x) ~= "number" or type(path[2].y) ~= "number" then
        return nil
    end
    return path[2].x, path[2].y
end

-- toward moves at speed toward goal. stop_distance is applied to the final
-- goal by the caller; a waypoint is an intermediate point and must not stop
-- the companion early.
function M.toward(from_x, from_y, goal_x, goal_y, speed, level_id, radius, stop_distance)
    local aim_x, aim_y = goal_x, goal_y
    local corner_x, corner_y = next_corner(level_id, from_x, from_y, goal_x, goal_y, radius, stop_distance)
    if corner_x then
        aim_x, aim_y = corner_x, corner_y
    end
    return steer.steer(from_x, from_y, aim_x, aim_y, speed, 0)
end

function M.owner_distance(from_x, from_y, owner_x, owner_y)
    local dx, dy = owner_x - from_x, owner_y - from_y
    return math.sqrt(dx * dx + dy * dy)
end

return M
