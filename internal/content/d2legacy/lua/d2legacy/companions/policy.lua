-- Tunables for the Paladin hireling.
--
-- Category hireable is the mercenary slot: one active record, dead or alive.
-- A later hireling type can reuse the same relationship with another class.

local M = {
    category = "hireable",
    class_name = "Paladin",
    token = "PA",
    max_active = 1,
    follow_distance = 3.5,
    stop_distance = 2.25,
    leash_distance = 30,
    aggro_radius = 8,
    speed = 5,
    pickup_radius = 2.5,
    think_interval = 1,
    inventory_width = 10,
    inventory_height = 4,
    revive_gold_per_level = 100,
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
        return "hireling:" .. player_id
    end
    return "hireling:" .. player_id .. ":" .. tostring(index)
end

function M.revive_cost(level)
    return math.max(1, level) * M.revive_gold_per_level
end

return M
