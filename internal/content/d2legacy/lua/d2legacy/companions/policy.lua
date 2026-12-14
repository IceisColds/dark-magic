-- Tunables for the first companion slice.
--
-- One active companion is a policy cap, not a limit of the save record or the
-- owned-unit relationship. Raising max_active, and giving later companions
-- their own durable IDs, is the extension point for a party of companions.

local M = {
    category = "companion",
    max_active = 1,
    follow_distance = 3.5,
    stop_distance = 2.25,
    leash_distance = 30,
    aggro_radius = 8,
    speed = 5,
    pickup_radius = 2.5,
    think_interval = 1,
    inventory_width = 4,
    inventory_height = 4,
    spawn_offset = 4,
    radius = 1,
    level = 1,
    strength = 25,
    dexterity = 25,
    defense = 15,
    attack_rating = 40,
    attack_min = 256,
    attack_max = 512,
    attack_range = 1.5,
    health = 40 * 256,
    group = 0,
}

function M.durable_id(player_id, index)
    if index == nil or index <= 1 then
        return "companion:" .. player_id
    end
    return "companion:" .. player_id .. ":" .. tostring(index)
end

return M
