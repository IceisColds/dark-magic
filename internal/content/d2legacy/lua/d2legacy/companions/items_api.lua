-- Presentation item API for the Paladin hireling's own layout.
--
-- The merc panel reads this snapshot and queues companion.move_item. Player
-- inventory commands stay on d2legacy.items.api so the two packs do not mix.

local ecs = require("engine.ecs/v1")
local intents = require("engine.command_intent/v1")
local snapshots = require("d2legacy.items.snapshot")

local M = { api = 1 }

local function player_id()
    local available, network = pcall(require, "engine.network/v1")
    if available then
        local status = network.status()
        if status.player_id and status.player_id ~= "" then
            return status.player_id
        end
    end
    return "local-player"
end

function M.durable_id()
    local owner = player_id()
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.companion" } })) do
        local sheet = ecs.get(entity, "d2legacy.companion")
        if sheet and sheet:get("player_id") == owner then
            return sheet:get("durable_id"), sheet
        end
    end
    return nil
end

function M.snapshot()
    local durable = M.durable_id()
    if not durable then
        return { items = {}, grids = { inventory = { width = 10, height = 4 } }, active_weapon_set = 0 }
    end
    return snapshots.for_owner(durable)
end

function M.move(item_id, destination, place_held)
    intents.submit("companion.move_item", {
        item_id = item_id,
        destination = destination,
        place_held = place_held == true,
    })
end

function M.allocate(skill_id)
    intents.submit("companion.allocate_skill", { skill_id = skill_id })
end

function M.revive()
    intents.submit("companion.revive", {})
end

return M
