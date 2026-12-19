-- Build the entity facts for one companion and the items it carries.
--
-- Spawn and save-restore share this module so a loaded companion is the same
-- kind of entity as one created with the spawn command. Appearance uses the
-- Fallen token as a visible placeholder until a dedicated companion body exists.

local ecs = require("engine.ecs/v1")
local policy = require("d2legacy.companions.policy")
local appearance = require("d2legacy.items.appearance")

local M = {}

local function whole(value, fallback)
    if type(value) == "number" and value >= 0 and value == math.floor(value) then
        return value
    end
    return fallback
end

local function decimal(value, fallback)
    if type(value) == "number" and value == value and value ~= math.huge and value > 0 then
        return value
    end
    return fallback
end

function M.sheet(player_id, durable_id, name, record, tick)
    record = record or {}
    local alive = record.alive ~= false
    local health = alive and whole(record.health_raw, policy.health) or 0
    local max_health = whole(record.max_health_raw, policy.health)
    if max_health < health then
        max_health = health
    end
    if max_health < 1 then
        max_health = policy.health
    end
    return {
        durable_id = durable_id,
        name = name,
        player_id = player_id,
        class_name = policy.class_name,
        level = whole(record.level, policy.level),
        experience = whole(record.experience, 0),
        alive = alive,
        max_mana = 15 + whole(record.level, policy.level) * 5,
        mana = whole(record.mana, alive and (15 + whole(record.level, policy.level) * 5) or 0),
        active_aura = whole(record.active_aura, 0),
        attack_skill = 0,
        strength = whole(record.strength, policy.strength),
        dexterity = whole(record.dexterity, policy.dexterity),
        base_defense = whole(record.defense, policy.defense),
        base_attack_rating = whole(record.attack_rating, policy.attack_rating),
        base_attack_min = whole(record.attack_min_raw, policy.attack_min),
        base_attack_max = whole(record.attack_max_raw, policy.attack_max),
        base_attack_range = decimal(record.attack_range, policy.attack_range),
        follow_distance = policy.follow_distance,
        stop_distance = policy.stop_distance,
        leash_distance = policy.leash_distance,
        aggro_radius = policy.aggro_radius,
        speed = policy.speed,
        pickup_radius = policy.pickup_radius,
        state = alive and "idle" or "dead",
        target_id = "",
        next_think_tick = tick or 0,
        think_interval = policy.think_interval,
    },
        health,
        max_health
end

function M.layout(durable_id)
    return {
        owner = durable_id,
        inventory_width = policy.inventory_width,
        inventory_height = policy.inventory_height,
        stash_width = 0,
        stash_height = 0,
        cube_width = 0,
        cube_height = 0,
        belt_capacity = 0,
        active_weapon_set = 0,
        vendor_width = 0,
        vendor_height = 0,
        carried_gold = 0,
        stashed_gold = 0,
    }
end

function M.actor(player, player_id, position, location, record, tick)
    local durable_id = record and record.durable_id
    if type(durable_id) ~= "string" or durable_id == "" then
        durable_id = policy.durable_id(player_id, 1)
    end
    local name = record and record.name
    if type(name) ~= "string" or name == "" then
        name = "Paladin"
    end
    local sheet, health, max_health = M.sheet(player_id, durable_id, name, record, tick)
    local alive = sheet.alive
    local components = {
        ["d2legacy.companion"] = sheet,
        ["d2legacy.owned_unit"] = {
            owner = player,
            owner_id = "player:" .. player_id,
            ultimate_owner_id = "player:" .. player_id,
            category = policy.category,
            group = policy.group,
            limit = policy.max_active,
            replacement = "reject",
            created_tick = tick or 0,
            expires_tick = 0,
            durable_id = durable_id,
            durable = true,
            unsummon = false,
            warp_with_owner = true,
            range_limited = false,
            active = true,
            survives_owner_death = true,
        },
        ["d2legacy.monster.identity"] = {
            spawn_id = durable_id,
            definition_id = "companion",
            base_id = "companion",
            graphics_id = "companion",
            seed = "1",
            treasure_class = "",
        },
        ["d2legacy.monster.stats"] = {
            level = sheet.level,
            spawn_player_count = 1,
            health = health,
            max_health = max_health,
            defense = sheet.base_defense,
            attack_rating = sheet.base_attack_rating,
            physical_min = sheet.base_attack_min,
            physical_max = sheet.base_attack_max,
            experience = 0,
            drain_percent = 0,
        },
        ["d2legacy.monster.type_flags"] = { demon = false, low_undead = false, high_undead = false },
        ["d2legacy.combat.melee_profile"] = {
            range = sheet.base_attack_range,
            physical_min = sheet.base_attack_min,
            physical_max = sheet.base_attack_max,
            primary_attack_rating = 0,
            primary_weapon_attack_rate = 0,
            primary_hand = "unarmed",
            secondary_range = 0,
            secondary_physical_min = 0,
            secondary_physical_max = 0,
            secondary_attack_rating = 0,
            secondary_weapon_attack_rate = 0,
            secondary_hand = "",
            dual_wield = false,
        },
        ["d2legacy.monster.appearance"] = {
            token = policy.token,
            mode = alive and "NU" or "DT",
            weapon_class = "HTH",
            name_key = name,
            components = "",
            death_sound = "",
            overlay_height = 0,
        },
        ["d2legacy.world.position"] = position,
        ["d2legacy.world.velocity"] = { x = 0, y = 0 },
        ["d2legacy.world.facing"] = { direction = 0, directions = 8 },
        ["d2legacy.world.location"] = location,
        ["d2legacy.world.collider"] = { radius = policy.radius },
        ["d2legacy.world.occupancy"] = { blocks_movement = alive },
        ["d2legacy.world.selectable"] = {
            id = durable_id,
            kind = "friendly",
            label = name,
            owner = player_id,
            radius = policy.radius,
            priority = 15,
        },
    }
    if alive then
        components["engine.world.velocity_mover"] = {}
    end
    return components, durable_id
end

function M.item(layout, item)
    -- Saved gear keeps the item code. The panel and the Paladin body both need
    -- the inventory graphic and the equipped composite rebuilt from that code.
    local look = appearance.for_code(item.code)
    return {
        ["d2legacy.item.identity"] = {
            owner = layout,
            id = item.id,
            code = item.code or "",
            item_types = "",
            material_flags = 0,
            identified = true,
            width = item.width or 1,
            height = item.height or 1,
            body_slots = item.body_slots or "",
            belt_eligible = false,
            base_cost = 0,
            applied_services = "",
        },
        ["d2legacy.item.placement"] = {
            container = item.container,
            x = item.x or 0,
            y = item.y or 0,
            slot = item.slot or "",
            belt_slot = 0,
            weapon_set = item.weapon_set or 0,
            page = 0,
        },
        ["d2legacy.item.melee"] = {
            range = item.range or 0,
            physical_min = item.attack_min_raw or 0,
            physical_max = item.attack_max_raw or 0,
            attack_rating = item.attack_rating or 0,
            attack_rate = 0,
            weapon_class = item.weapon_class or "",
        },
        ["d2legacy.item.armor"] = {
            defense = item.defense or 0,
            base_defense_max = item.defense or 0,
            speed_penalty = 0,
        },
        ["d2legacy.item.presentation"] = {
            inventory_dc6 = look.inventory_dc6,
            world_dc6 = look.world_dc6,
            world_animated = look.world_animated,
            composite = look.composite,
            weapon_class = look.weapon_class,
        },
    }
end

function M.beside(position)
    return { x = position:get("x") + policy.spawn_offset, y = position:get("y") }
end

function M.location_snapshot(location)
    return { act = location:get("act"), level_id = location:get("level_id") }
end

function M.create(player, player_id, record, tick)
    local position = ecs.get(player, "d2legacy.world.position")
    local location = ecs.get(player, "d2legacy.world.location")
    assert(position and location, "companion owner has no position")
    local components, durable_id =
        M.actor(player, player_id, M.beside(position), M.location_snapshot(location), record, tick)
    local actor = ecs.create(components)
    local layout = ecs.create({ ["d2legacy.items.layout"] = M.layout(durable_id) })
    for _, skill in ipairs((record and record.skills) or {}) do
        if
            type(skill) == "table"
            and type(skill.id) == "number"
            and type(skill.level) == "number"
            and skill.level > 0
        then
            ecs.create({
                ["d2legacy.hireling.skill"] = { owner = actor, skill_id = skill.id, level = skill.level },
            })
        end
    end
    for _, item in ipairs((record and record.items) or {}) do
        if type(item) == "table" and type(item.id) == "string" and item.id ~= "" then
            ecs.create(M.item(layout, item))
        end
    end
    return actor, layout, durable_id
end

return M
