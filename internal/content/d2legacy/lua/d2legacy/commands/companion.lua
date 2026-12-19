-- Player and save commands for one owned companion.
--
-- Spawn and give are ordinary player commands. Restore is system authority
-- because a client must not be able to mint saved gear. A second spawn while
-- a living companion exists does nothing, so the debug key can be pressed
-- again without failing the tick.

local commands = require("engine.authority_command/v1")
local ecs = require("engine.ecs/v1")
local follow = require("d2legacy.companions.follow")
local gear = require("d2legacy.companions.gear")
local materialize = require("d2legacy.companions.materialize")
local placement = require("d2legacy.items.placement")
local policy = require("d2legacy.companions.policy")
local skills = require("d2legacy.companions.skills")
local world = require("d2legacy.items.world")

local M = {}

local function player_entity(player_id)
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.player.identity" } })) do
        if ecs.get(entity, "d2legacy.player.identity"):get("player") == player_id then
            return entity
        end
    end
    return nil
end

local function owned(player_id)
    local result = {}
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.companion" } })) do
        local sheet = ecs.get(entity, "d2legacy.companion")
        if sheet and sheet:get("player_id") == player_id then
            result[#result + 1] = entity
        end
    end
    return result
end

local function living(player_id)
    local result = {}
    for _, entity in ipairs(owned(player_id)) do
        local sheet = ecs.get(entity, "d2legacy.companion")
        local stats = ecs.get(entity, "d2legacy.monster.stats")
        if sheet:get("alive") and stats and stats:get("health") > 0 then
            result[#result + 1] = entity
        end
    end
    return result
end

local function skill_levels(owner)
    local levels = {}
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.hireling.skill" } })) do
        local skill = ecs.get(entity, "d2legacy.hireling.skill")
        if skill and skill:get("owner"):id() == owner:id() then
            levels[skill:get("skill_id")] = skill:get("level")
        end
    end
    return levels
end

local function by_durable_id(durable_id)
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.companion" } })) do
        if ecs.get(entity, "d2legacy.companion"):get("durable_id") == durable_id then
            return entity
        end
    end
    return nil
end

local function layout_for(durable_id)
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.items.layout" } })) do
        if ecs.get(entity, "d2legacy.items.layout"):get("owner") == durable_id then
            return entity
        end
    end
    return nil
end

function M.validate_spawn(command)
    local payload = command.payload or {}
    assert(type(payload) == "table", "companion spawn payload is required")
    assert(payload.name == nil or type(payload.name) == "string", "companion name must be a string")
    assert(payload.name == nil or #payload.name <= 24, "companion name is too long")
end

function M.apply_spawn(command)
    local player_id = command.player
    local player = player_entity(player_id)
    if not player or #owned(player_id) >= policy.max_active then
        return
    end
    local name = command.payload and command.payload.name or ""
    materialize.create(player, player_id, { name = name }, command.tick)
end

local function world_items()
    return ecs.query({
        any = {
            "d2legacy.item.identity",
            "d2legacy.item.placement",
            "d2legacy.world.selectable",
            "d2legacy.world.position",
            "d2legacy.items.layout",
            "d2legacy.companion",
        },
    })
end

local function item_by_id(entities, item_id)
    for _, entity in ipairs(entities) do
        local selected = ecs.get(entity, "d2legacy.world.selectable")
        local placed = ecs.get(entity, "d2legacy.item.placement")
        if selected and placed and selected:get("id") == item_id and placed:get("container") == "world" then
            return entity
        end
    end
    return nil
end

local function nearest_item(companion, entities)
    local origin = ecs.get(companion, "d2legacy.world.position")
    local radius = ecs.get(companion, "d2legacy.companion"):get("pickup_radius")
    local best, best_distance, best_id
    for _, entity in ipairs(entities) do
        local placed = ecs.get(entity, "d2legacy.item.placement")
        local position = ecs.get(entity, "d2legacy.world.position")
        local selected = ecs.get(entity, "d2legacy.world.selectable")
        if placed and position and selected and placed:get("container") == "world" then
            local distance =
                follow.owner_distance(origin:get("x"), origin:get("y"), position:get("x"), position:get("y"))
            local id = selected:get("id")
            if
                distance <= radius
                and (not best or distance < best_distance or (distance == best_distance and id < best_id))
            then
                best, best_distance, best_id = entity, distance, id
            end
        end
    end
    return best
end

function M.validate_give(command)
    local payload = command.payload or {}
    assert(type(payload) == "table", "companion give payload is required")
    assert(payload.item_id == nil or type(payload.item_id) == "string", "companion item ID must be a string")
    assert(payload.item_id == nil or #payload.item_id <= 128, "companion item ID is too long")
end

function M.apply_give(command)
    local companions = living(command.player)
    if #companions == 0 then
        return
    end
    local companion = companions[1]
    local entities = world_items()
    local payload = command.payload or {}
    local item
    if payload.item_id and payload.item_id ~= "" then
        item = item_by_id(entities, payload.item_id)
    else
        item = nearest_item(companion, entities)
    end
    if not item then
        return
    end
    local origin = ecs.get(companion, "d2legacy.world.position")
    local item_position = ecs.get(item, "d2legacy.world.position")
    if not origin or not item_position then
        return
    end
    local distance =
        follow.owner_distance(origin:get("x"), origin:get("y"), item_position:get("x"), item_position:get("y"))
    if distance > ecs.get(companion, "d2legacy.companion"):get("pickup_radius") then
        return
    end
    local layout = layout_for(ecs.get(companion, "d2legacy.companion"):get("durable_id"))
    if not layout or not gear.transfer(item, layout, entities) then
        return
    end
    world.clear(item)
end

local function valid_record(record)
    return type(record) == "table"
        and type(record.durable_id) == "string"
        and record.durable_id ~= ""
        and #record.durable_id <= 64
        and (record.items == nil or type(record.items) == "table")
end

local function hireling_item(entities, layout, item_id)
    for _, entity in ipairs(entities) do
        local item = ecs.get(entity, "d2legacy.item.identity")
        if item and item:get("owner"):id() == layout:id() and item:get("id") == item_id then
            return entity, item
        end
    end
    return nil
end

function M.validate_move(command)
    local payload = command.payload or {}
    assert(type(payload.item_id) == "string" and payload.item_id ~= "", "hireling item is required")
    assert(type(payload.destination) == "table", "hireling destination is required")
    assert(
        payload.destination.container == "inventory"
            or payload.destination.container == "equipment"
            or payload.destination.container == "held",
        "hireling items stay in the hireling pack"
    )
end

function M.apply_move(command)
    local companions = owned(command.player)
    if #companions == 0 then
        return
    end
    local sheet = ecs.get(companions[1], "d2legacy.companion")
    local layout = layout_for(sheet:get("durable_id"))
    if not layout then
        return
    end
    local entities = world_items()
    local item_entity, item = hireling_item(entities, layout, command.payload.item_id)
    if not item_entity then
        return
    end
    local destination = command.payload.destination
    local ok, displaced = pcall(
        placement.validate,
        ecs.get(layout, "d2legacy.items.layout"),
        item_entity,
        item,
        destination,
        entities,
        command.payload.place_held == true
    )
    if not ok then
        return
    end
    placement.set(ecs.get(item_entity, "d2legacy.item.placement"), destination)
    if displaced then
        placement.set(ecs.get(displaced, "d2legacy.item.placement"), {
            container = "held",
            x = 0,
            y = 0,
            slot = "",
            belt_slot = 0,
            weapon_set = 0,
            page = 0,
        })
    end
end

function M.validate_allocate(command)
    local payload = command.payload or {}
    assert(type(payload.skill_id) == "number", "hireling skill is required")
end

function M.apply_allocate(command)
    local companions = owned(command.player)
    if #companions == 0 then
        return
    end
    local hireling = companions[1]
    local sheet = ecs.get(hireling, "d2legacy.companion")
    if not sheet:get("alive") then
        return
    end
    local levels = skill_levels(hireling)
    local skill_id = command.payload.skill_id
    if not skills.can_allocate(sheet:get("level"), levels, skill_id) then
        return
    end
    local found = false
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.hireling.skill" } })) do
        local skill = ecs.get(entity, "d2legacy.hireling.skill")
        if skill and skill:get("owner"):id() == hireling:id() and skill:get("skill_id") == skill_id then
            skill:set("level", skill:get("level") + 1)
            found = true
        end
    end
    if not found then
        ecs.create({
            ["d2legacy.hireling.skill"] = { owner = hireling, skill_id = skill_id, level = 1 },
        })
    end
end

function M.validate_aura(command)
    local payload = command.payload or {}
    assert(type(payload.skill_id) == "number", "hireling aura is required")
end

function M.apply_aura(command)
    local companions = owned(command.player)
    if #companions == 0 then
        return
    end
    local hireling = companions[1]
    local sheet = ecs.get(hireling, "d2legacy.companion")
    local skill_id = command.payload.skill_id
    if skill_id == 0 then
        sheet:set("active_aura", 0)
        return
    end
    local skill = skills.skill(skill_id)
    local levels = skill_levels(hireling)
    if skill and skill.offensive and (levels[skill_id] or 0) > 0 then
        sheet:set("active_aura", skill_id)
    end
end

function M.validate_revive(command)
    assert(type(command.payload or {}) == "table", "hireling revive payload is required")
end

function M.apply_revive(command)
    local companions = owned(command.player)
    if #companions == 0 then
        return
    end
    local hireling = companions[1]
    local sheet = ecs.get(hireling, "d2legacy.companion")
    local stats = ecs.get(hireling, "d2legacy.monster.stats")
    if sheet:get("alive") or not stats then
        return
    end
    local layout = nil
    for _, entity in ipairs(ecs.query({ all = { "d2legacy.items.layout" } })) do
        if ecs.get(entity, "d2legacy.items.layout"):get("owner") == command.player then
            layout = entity
        end
    end
    if not layout then
        return
    end
    local purse = ecs.get(layout, "d2legacy.items.layout")
    local cost = policy.revive_cost(sheet:get("level"))
    if purse:get("carried_gold") < cost then
        return
    end
    purse:set("carried_gold", purse:get("carried_gold") - cost)
    stats:set("health", stats:get("max_health"))
    sheet:set("alive", true)
    sheet:set("state", "idle")
    local appearance = ecs.get(hireling, "d2legacy.monster.appearance")
    if appearance then
        appearance:set("mode", "NU")
    end
    if not ecs.get(hireling, "d2legacy.world.collider") then
        ecs.set(hireling, "d2legacy.world.collider", { radius = policy.radius })
    end
    local occupancy = ecs.get(hireling, "d2legacy.world.occupancy")
    if occupancy then
        occupancy:set("blocks_movement", true)
    end
    if not ecs.get(hireling, "engine.world.velocity_mover") then
        ecs.set(hireling, "engine.world.velocity_mover", {})
    end
    ecs.remove(hireling, "d2legacy.monster.death")
end

function M.validate_restore(command)
    local payload = command.payload
    assert(type(payload) == "table", "companion restore payload is required")
    assert(type(payload.player) == "string" and payload.player ~= "", "companion owner is required")
    assert(type(payload.companions) == "table" and #payload.companions >= 1, "companion records are required")
    assert(#payload.companions <= 8, "too many companion records")
    for _, record in ipairs(payload.companions) do
        assert(valid_record(record), "companion record is invalid")
    end
end

function M.apply_restore(command)
    local payload = command.payload
    local player = player_entity(payload.player)
    assert(player, "companion restore requires a live player")
    local records = {}
    for _, record in ipairs(payload.companions) do
        records[#records + 1] = record
    end
    table.sort(records, function(left, right)
        return left.durable_id < right.durable_id
    end)
    for _, record in ipairs(records) do
        if #owned(payload.player) >= policy.max_active then
            return
        end
        if not by_durable_id(record.durable_id) then
            materialize.create(player, payload.player, record, command.tick)
        end
    end
end

function M.register()
    commands.register({
        kind = "companion.spawn",
        authorities = { "player" },
        validate = M.validate_spawn,
        apply = M.apply_spawn,
    })
    commands.register({
        kind = "companion.give",
        authorities = { "player" },
        validate = M.validate_give,
        apply = M.apply_give,
    })
    commands.register({
        kind = "companion.move_item",
        authorities = { "player" },
        validate = M.validate_move,
        apply = M.apply_move,
    })
    commands.register({
        kind = "companion.allocate_skill",
        authorities = { "player" },
        validate = M.validate_allocate,
        apply = M.apply_allocate,
    })
    commands.register({
        kind = "companion.select_aura",
        authorities = { "player" },
        validate = M.validate_aura,
        apply = M.apply_aura,
    })
    commands.register({
        kind = "companion.revive",
        authorities = { "player" },
        validate = M.validate_revive,
        apply = M.apply_revive,
    })
    commands.register({
        kind = "system.companion.restore",
        authorities = { "system", "administrator" },
        validate = M.validate_restore,
        apply = M.apply_restore,
    })
end

return M
