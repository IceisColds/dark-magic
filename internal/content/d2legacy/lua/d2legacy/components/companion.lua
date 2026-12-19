-- Sheet and behavior facts for a player-owned companion.
--
-- Combat health and the resolved weapon profile stay on the shared monster
-- and melee components. This record keeps the durable base sheet, so equipping
-- a weapon cannot permanently inflate the values that are saved.

local ecs = require("engine.ecs/v1")
local M = {}

function M.register()
    ecs.component({
        name = "d2legacy.companion",
        fields = {
            { name = "durable_id", type = "string" },
            { name = "name", type = "string" },
            { name = "player_id", type = "string" },
            { name = "class_name", type = "string" },
            { name = "level", type = "i64" },
            { name = "experience", type = "i64" },
            { name = "alive", type = "bool" },
            { name = "mana", type = "i64" },
            { name = "max_mana", type = "i64" },
            { name = "active_aura", type = "i64" },
            { name = "attack_skill", type = "i64" },
            { name = "strength", type = "i64" },
            { name = "dexterity", type = "i64" },
            { name = "base_defense", type = "i64" },
            { name = "base_attack_rating", type = "i64" },
            { name = "base_attack_min", type = "i64" },
            { name = "base_attack_max", type = "i64" },
            { name = "base_attack_range", type = "f64" },
            { name = "follow_distance", type = "f64" },
            { name = "stop_distance", type = "f64" },
            { name = "leash_distance", type = "f64" },
            { name = "aggro_radius", type = "f64" },
            { name = "speed", type = "f64" },
            { name = "pickup_radius", type = "f64" },
            { name = "state", type = "string" },
            { name = "target_id", type = "string" },
            { name = "next_think_tick", type = "i64" },
            { name = "think_interval", type = "i64" },
        },
    })
    ecs.component({
        name = "d2legacy.hireling.skill",
        fields = {
            { name = "owner", type = "entity" },
            { name = "skill_id", type = "i64" },
            { name = "level", type = "i64" },
        },
    })
end

return M
