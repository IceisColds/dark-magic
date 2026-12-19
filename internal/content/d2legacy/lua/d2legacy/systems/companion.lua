-- Keep a companion beside its owner and fighting nearby hostiles.
--
-- Monster AI is intentionally not reused: it selects players. This system
-- selects hostiles, then either requests the shared melee resolver or steers
-- with the generic velocity integrator. Gear projection runs earlier in the
-- tick so an equipped weapon is already on the melee profile.

local ecs = require("engine.ecs/v1")
local combat_target = require("d2legacy.gameplay.combat_target")
local follow = require("d2legacy.companions.follow")
local gear = require("d2legacy.companions.gear")
local progression = require("d2legacy.companions.progression")
local skills = require("d2legacy.companions.skills")
local targets = require("d2legacy.companions.targets")

local M = {}

local function stop(velocity)
    velocity:set("x", 0)
    velocity:set("y", 0)
end

local function same_level(left, right)
    local first = ecs.get(left, "d2legacy.world.location")
    local second = ecs.get(right, "d2legacy.world.location")
    return first
        and second
        and first:get("act") == second:get("act")
        and first:get("level_id") == second:get("level_id")
end

local function layout_for(entities, durable_id)
    for _, entity in ipairs(entities) do
        local layout = ecs.get(entity, "d2legacy.items.layout")
        if layout and layout:get("owner") == durable_id then
            return entity
        end
    end
    return nil
end

local function skill_levels(entities, owner)
    local levels = {}
    for _, entity in ipairs(entities) do
        local skill = ecs.get(entity, "d2legacy.hireling.skill")
        if skill and skill:get("owner"):id() == owner:id() then
            levels[skill:get("skill_id")] = skill:get("level")
        end
    end
    return levels
end

local function equipped(entities, layout_entity)
    local weapon, defense = nil, 0
    if not layout_entity then
        return nil, 0
    end
    for _, entity in ipairs(entities) do
        local item = ecs.get(entity, "d2legacy.item.identity")
        local placed = ecs.get(entity, "d2legacy.item.placement")
        if
            item
            and placed
            and item:get("owner"):id() == layout_entity:id()
            and placed:get("container") == "equipment"
        then
            local armor = ecs.get(entity, "d2legacy.item.armor")
            if armor then
                defense = defense + armor:get("defense")
            end
            if placed:get("slot") == "rarm" then
                weapon = ecs.get(entity, "d2legacy.item.melee")
            end
        end
    end
    return weapon, defense
end

local function clear_world(structural, entity)
    for _, name in ipairs({
        "d2legacy.world.selectable",
        "d2legacy.world.inactive",
        "d2legacy.world.room_resident",
        "d2legacy.world.room_attach",
        "d2legacy.world.location",
        "d2legacy.world.position",
    }) do
        if ecs.get(entity, name) then
            structural:remove(entity, name)
        end
    end
end

-- A drop between the player and the companion stays with the player.
local function should_pick_up(companion, owner, item)
    local origin = ecs.get(companion, "d2legacy.world.position")
    local owner_position = ecs.get(owner, "d2legacy.world.position")
    local item_position = ecs.get(item, "d2legacy.world.position")
    if not origin or not owner_position or not item_position then
        return false
    end
    local companion_distance =
        follow.owner_distance(origin:get("x"), origin:get("y"), item_position:get("x"), item_position:get("y"))
    local owner_distance = follow.owner_distance(
        owner_position:get("x"),
        owner_position:get("y"),
        item_position:get("x"),
        item_position:get("y")
    )
    local radius = ecs.get(companion, "d2legacy.companion"):get("pickup_radius")
    return companion_distance <= radius and companion_distance < owner_distance
end

function M.register()
    ecs.system({
        id = "d2legacy.companion.equipment",
        phase = "pre_simulation",
        query = {
            any = {
                "d2legacy.companion",
                "d2legacy.items.layout",
                "d2legacy.item.identity",
                "d2legacy.item.placement",
                "d2legacy.hireling.skill",
            },
            none = { "d2legacy.world.inactive" },
        },
        read = {
            "d2legacy.companion",
            "d2legacy.items.layout",
            "d2legacy.item.identity",
            "d2legacy.item.placement",
            "d2legacy.item.melee",
            "d2legacy.item.armor",
            "d2legacy.monster.stats",
            "d2legacy.combat.melee_profile",
            "d2legacy.hireling.skill",
        },
        write = { "d2legacy.companion", "d2legacy.monster.stats", "d2legacy.combat.melee_profile" },
        update = function(_, entities)
            for _, companion in ipairs(entities) do
                local sheet = ecs.get(companion, "d2legacy.companion")
                local stats = ecs.get(companion, "d2legacy.monster.stats")
                local profile = ecs.get(companion, "d2legacy.combat.melee_profile")
                if sheet and stats and profile then
                    local level = progression.level_for(sheet:get("experience"))
                    if level > sheet:get("level") then
                        sheet:set("level", level)
                        stats:set("level", level)
                    end
                    local weapon, armor = equipped(entities, layout_for(entities, sheet:get("durable_id")))
                    local learned = skill_levels(entities, companion)
                    local modifiers = skills.modifiers(learned, sheet:get("active_aura"))
                    local max_mana = 15 + sheet:get("level") * 5
                    sheet:set("max_mana", max_mana)
                    if sheet:get("alive") and sheet:get("mana") < max_mana then
                        sheet:set("mana", math.min(max_mana, sheet:get("mana") + 1))
                    end
                    local minimum = weapon and weapon:get("physical_min") or sheet:get("base_attack_min")
                    local maximum = weapon and weapon:get("physical_max") or sheet:get("base_attack_max")
                    minimum = math.floor(minimum * (100 + modifiers.damage_percent) / 100)
                    maximum = math.floor(maximum * (100 + modifiers.damage_percent) / 100)
                    local range = weapon and weapon:get("range") or sheet:get("base_attack_range")
                    local rating = sheet:get("base_attack_rating") + (weapon and weapon:get("attack_rating") or 0)
                    stats:set("defense", sheet:get("base_defense") + armor + modifiers.defense_bonus)
                    stats:set("attack_rating", rating)
                    stats:set("physical_min", minimum)
                    stats:set("physical_max", maximum)
                    profile:set("range", range)
                    profile:set("physical_min", minimum)
                    profile:set("physical_max", maximum)
                    profile:set("primary_attack_rating", weapon and weapon:get("attack_rating") or 0)
                    profile:set("primary_weapon_attack_rate", weapon and weapon:get("attack_rate") or 0)
                    profile:set("primary_hand", weapon and "rarm" or "unarmed")
                    profile:set("secondary_range", 0)
                    profile:set("secondary_physical_min", 0)
                    profile:set("secondary_physical_max", 0)
                    profile:set("secondary_attack_rating", 0)
                    profile:set("secondary_weapon_attack_rate", 0)
                    profile:set("secondary_hand", "")
                    profile:set("dual_wield", false)
                end
            end
        end,
    })

    ecs.system({
        id = "d2legacy.companion.behavior",
        phase = "intent",
        query = {
            any = {
                "d2legacy.companion",
                "d2legacy.world.selectable",
                "d2legacy.item.identity",
                "d2legacy.items.layout",
                "d2legacy.hireling.skill",
            },
            none = { "d2legacy.world.inactive" },
        },
        read = {
            "d2legacy.companion",
            "d2legacy.owned_unit",
            "d2legacy.world.selectable",
            "d2legacy.world.position",
            "d2legacy.world.location",
            "d2legacy.world.collider",
            "d2legacy.monster.stats",
            "d2legacy.player.vitals",
            "d2legacy.combat.melee_profile",
            "d2legacy.hireling.skill",
            "d2legacy.item.identity",
            "d2legacy.item.placement",
            "d2legacy.items.layout",
        },
        write = {
            "d2legacy.companion",
            "d2legacy.combat.melee_profile",
            "d2legacy.monster.stats",
            "d2legacy.world.velocity",
            "d2legacy.world.position",
            "d2legacy.world.location",
            "d2legacy.combat.basic_attack_request",
            "d2legacy.item.identity",
            "d2legacy.item.placement",
            "d2legacy.world.selectable",
            "d2legacy.world.inactive",
            "d2legacy.world.room_resident",
            "d2legacy.world.room_attach",
        },
        update = function(context, entities, structural)
            for _, companion in ipairs(entities) do
                local sheet = ecs.get(companion, "d2legacy.companion")
                local velocity = ecs.get(companion, "d2legacy.world.velocity")
                local relation = ecs.get(companion, "d2legacy.owned_unit")
                local position = ecs.get(companion, "d2legacy.world.position")
                local stats = ecs.get(companion, "d2legacy.monster.stats")
                if
                    sheet
                    and sheet:get("alive")
                    and velocity
                    and relation
                    and position
                    and stats
                    and stats:get("health") > 0
                then
                    local owner = relation:get("owner")
                    local owner_position = ecs.get(owner, "d2legacy.world.position")
                    if owner_position then
                        local layout = layout_for(entities, sheet:get("durable_id"))
                        if layout then
                            for _, item in ipairs(entities) do
                                local placed = ecs.get(item, "d2legacy.item.placement")
                                if
                                    placed
                                    and placed:get("container") == "world"
                                    and should_pick_up(companion, owner, item)
                                    and gear.transfer(item, layout, entities)
                                then
                                    clear_world(structural, item)
                                end
                            end
                        end
                        if sheet:get("next_think_tick") <= context.tick then
                            sheet:set("next_think_tick", context.tick + sheet:get("think_interval"))
                            local owner_x, owner_y = owner_position:get("x"), owner_position:get("y")
                            local here_x, here_y = position:get("x"), position:get("y")
                            if not same_level(companion, owner) then
                                local owner_location = ecs.get(owner, "d2legacy.world.location")
                                local companion_location = ecs.get(companion, "d2legacy.world.location")
                                companion_location:set("act", owner_location:get("act"))
                                companion_location:set("level_id", owner_location:get("level_id"))
                                position:set("x", owner_x + sheet:get("stop_distance"))
                                position:set("y", owner_y)
                                stop(velocity)
                                sheet:set("state", "follow")
                                sheet:set("target_id", "")
                                structural:remove(companion, "d2legacy.combat.basic_attack_request")
                            else
                                local candidates = {}
                                for _, entity in ipairs(entities) do
                                    local facts = combat_target.unit(companion, entity)
                                    if facts then
                                        candidates[#candidates + 1] = {
                                            id = facts.id,
                                            distance = facts.distance,
                                            facts = facts,
                                        }
                                    end
                                end
                                local chosen =
                                    targets.choose(candidates, sheet:get("aggro_radius"), sheet:get("target_id"))
                                local facts
                                for _, candidate in ipairs(candidates) do
                                    if candidate.id == chosen then
                                        facts = candidate.facts
                                    end
                                end
                                local profile = ecs.get(companion, "d2legacy.combat.melee_profile")
                                local level = ecs.get(companion, "d2legacy.world.location")
                                if facts and profile and combat_target.in_melee_range(facts, profile:get("range")) then
                                    sheet:set("state", "attack")
                                    sheet:set("target_id", facts.id)
                                    sheet:set("experience", sheet:get("experience") + 1)
                                    local learned = skill_levels(entities, companion)
                                    local attack, attack_level = skills.attack_skill(learned)
                                    local cost = skills.mana_cost(attack, attack_level)
                                    if attack and sheet:get("mana") >= cost then
                                        sheet:set("mana", sheet:get("mana") - cost)
                                        sheet:set("attack_skill", attack.id)
                                        local bonus = attack_level * 64
                                        profile:set("physical_min", profile:get("physical_min") + bonus)
                                        profile:set("physical_max", profile:get("physical_max") + bonus)
                                        stats:set("physical_min", stats:get("physical_min") + bonus)
                                        stats:set("physical_max", stats:get("physical_max") + bonus)
                                    else
                                        sheet:set("attack_skill", 0)
                                    end
                                    stop(velocity)
                                    structural:set(companion, "d2legacy.combat.basic_attack_request", {
                                        target_id = facts.id,
                                        request_tick = context.tick,
                                        hand = "rarm",
                                    })
                                elseif facts then
                                    sheet:set("state", "chase")
                                    sheet:set("target_id", facts.id)
                                    local vx, vy = follow.toward(
                                        here_x,
                                        here_y,
                                        facts.target_x,
                                        facts.target_y,
                                        sheet:get("speed"),
                                        level:get("level_id"),
                                        ecs.get(companion, "d2legacy.world.collider"):get("radius"),
                                        sheet:get("stop_distance")
                                    )
                                    velocity:set("x", vx)
                                    velocity:set("y", vy)
                                    structural:remove(companion, "d2legacy.combat.basic_attack_request")
                                else
                                    local distance = follow.owner_distance(here_x, here_y, owner_x, owner_y)
                                    sheet:set("target_id", "")
                                    structural:remove(companion, "d2legacy.combat.basic_attack_request")
                                    if distance > sheet:get("leash_distance") then
                                        position:set("x", owner_x + sheet:get("stop_distance"))
                                        position:set("y", owner_y)
                                        stop(velocity)
                                        sheet:set("state", "follow")
                                    elseif distance > sheet:get("follow_distance") then
                                        local vx, vy = follow.toward(
                                            here_x,
                                            here_y,
                                            owner_x,
                                            owner_y,
                                            sheet:get("speed"),
                                            level:get("level_id"),
                                            ecs.get(companion, "d2legacy.world.collider"):get("radius"),
                                            sheet:get("stop_distance")
                                        )
                                        velocity:set("x", vx)
                                        velocity:set("y", vy)
                                        sheet:set("state", "follow")
                                    else
                                        stop(velocity)
                                        sheet:set("state", "idle")
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end,
    })
end

return M
