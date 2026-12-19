local test = require("d2legacy.tests/v1")

local fixtures = require("d2legacy.tests.support.fixtures")
local skill_records = require("d2legacy.companions.skill_fixture")

local function companion()
    local ecs = require("engine.ecs/v1")
    return ecs.query({ all = { "d2legacy.companion" } })[1]
end

local function enter_player()
    return test.submit_system({
        tick = 1,
        sequence = 1,
        kind = "system.player.enter",
        payload = fixtures.player_entry({ x = 10, y = 12 }),
    })
end

return test.suite({
    name = "companion behavior",
    profile = "authority",
    tier = "fast",
    records = skill_records.authority_records,
    cases = {
        test.case("a_spawned_companion_follows_until_it_is_beside_the_player", {
            enter_player(),
            test.step(1),
            test.submit({
                tick = 2,
                sequence = 1,
                player = "alice",
                kind = "companion.spawn",
                payload = { name = "Ash" },
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local sheet = ecs.get(actor, "d2legacy.companion")
                local velocity = ecs.get(actor, "d2legacy.world.velocity")
                local position = ecs.get(actor, "d2legacy.world.position")
                local relation = ecs.get(actor, "d2legacy.owned_unit")
                test.expect(sheet:get("name")):equals("Ash")
                test.expect(sheet:get("state")):equals("follow")
                test.expect(relation:get("owner_id")):equals("player:alice")
                test.expect(relation:get("category")):equals("hireable")
                test.expect(sheet:get("class_name")):equals("Paladin")
                test.assert(velocity:get("x") < 0 or position:get("x") < 14, "companion did not move toward the player")
                test.expect(#ecs.query({ all = { "d2legacy.items.layout" } }) >= 2):is_true()
            end),
            test.submit({
                tick = 3,
                sequence = 2,
                player = "alice",
                kind = "companion.spawn",
                payload = {},
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                test.expect(#ecs.query({ all = { "d2legacy.companion" } })):equals(1)
                local actor = companion()
                ecs.get(actor, "d2legacy.world.position"):set("x", 12)
                ecs.get(actor, "d2legacy.world.position"):set("y", 12)
            end),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                test.expect(ecs.get(actor, "d2legacy.companion"):get("state")):equals("idle")
                test.expect(ecs.get(actor, "d2legacy.world.velocity"):get("x")):equals(0)
                test.expect(ecs.get(actor, "d2legacy.world.velocity"):get("y")):equals(0)
            end),
        }),
        test.case("a_far_owner_leashes_the_companion_back", {
            enter_player(),
            test.step(1),
            test.submit({
                tick = 2,
                sequence = 1,
                player = "alice",
                kind = "companion.spawn",
                payload = {},
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local player = ecs.query({ all = { "d2legacy.player.identity" } })[1]
                ecs.get(player, "d2legacy.world.position"):set("x", 80)
            end),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local position = ecs.get(companion(), "d2legacy.world.position")
                test.expect(position:get("x")):equals(82.25)
                test.expect(position:get("y")):equals(12)
            end),
        }),
        test.case("a_nearby_hostile_is_attacked_and_a_close_weapon_is_equipped", {
            enter_player(),
            test.step(1),
            test.submit({
                tick = 2,
                sequence = 1,
                player = "alice",
                kind = "companion.spawn",
                payload = {},
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local position = ecs.get(actor, "d2legacy.world.position")
                ecs.create({
                    ["d2legacy.monster.identity"] = {
                        spawn_id = "target",
                        definition_id = "target",
                        base_id = "",
                        graphics_id = "",
                        seed = "1",
                        treasure_class = "",
                    },
                    ["d2legacy.monster.stats"] = {
                        level = 1,
                        spawn_player_count = 1,
                        health = 4096,
                        max_health = 4096,
                        defense = 0,
                        attack_rating = 0,
                        physical_min = 0,
                        physical_max = 0,
                        experience = 0,
                        drain_percent = 0,
                    },
                    ["d2legacy.monster.type_flags"] = { demon = false, low_undead = false, high_undead = false },
                    ["d2legacy.world.position"] = { x = position:get("x") + 0.5, y = position:get("y") },
                    ["d2legacy.world.location"] = { act = 1, level_id = 1 },
                    ["d2legacy.world.collider"] = { radius = 1 },
                    ["d2legacy.world.occupancy"] = { blocks_movement = true },
                    ["d2legacy.world.selectable"] = {
                        id = "monster:target",
                        kind = "hostile",
                        label = "Target",
                        owner = "",
                        radius = 1,
                        priority = 1,
                    },
                    ["d2legacy.world.stationary"] = {},
                })
                local find = require("d2legacy.items.find")
                local layout = find.layout("alice")
                ecs.create({
                    ["d2legacy.item.identity"] = {
                        owner = layout,
                        id = "sword",
                        code = "ssd",
                        item_types = "",
                        material_flags = 0,
                        identified = true,
                        width = 1,
                        height = 1,
                        body_slots = "rarm",
                        belt_eligible = false,
                        base_cost = 0,
                        applied_services = "",
                    },
                    ["d2legacy.item.placement"] = {
                        container = "world",
                        x = 0,
                        y = 0,
                        slot = "",
                        belt_slot = 0,
                        weapon_set = 0,
                        page = 0,
                    },
                    ["d2legacy.item.melee"] = {
                        range = 2,
                        physical_min = 512,
                        physical_max = 1024,
                        attack_rating = 10,
                        attack_rate = 0,
                        weapon_class = "1hs",
                    },
                    ["d2legacy.item.armor"] = { defense = 0, base_defense_max = 0, speed_penalty = 0 },
                    ["d2legacy.world.selectable"] = {
                        id = "item:sword",
                        kind = "item",
                        label = "Sword",
                        owner = "",
                        radius = 0.5,
                        priority = 1,
                    },
                    ["d2legacy.world.position"] = { x = position:get("x"), y = position:get("y") },
                    ["d2legacy.world.location"] = { act = 1, level_id = 1 },
                })
            end),
            test.submit({
                tick = 3,
                sequence = 2,
                player = "alice",
                kind = "companion.give",
                payload = { item_id = "item:sword" },
            }),
            test.step(2),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local sheet = ecs.get(actor, "d2legacy.companion")
                test.expect(sheet:get("state")):equals("attack")
                test.expect(sheet:get("target_id")):equals("monster:target")
                local events = ecs.query({ all = { "d2legacy.combat.melee_event" } })
                local found = false
                for _, event in ipairs(events) do
                    if ecs.get(event, "d2legacy.combat.melee_event"):get("attacker_id") == "hireling:alice" then
                        found = true
                    end
                end
                test.expect(found):is_true()
                local placed
                for _, entity in ipairs(ecs.query({ all = { "d2legacy.item.identity" } })) do
                    if ecs.get(entity, "d2legacy.item.identity"):get("id") == "sword" then
                        placed = ecs.get(entity, "d2legacy.item.placement")
                    end
                end
                test.expect(placed:get("container")):equals("equipment")
                test.expect(placed:get("slot")):equals("rarm")
                test.expect(ecs.get(actor, "d2legacy.combat.melee_profile"):get("physical_min")):equals(512)
                test.expect(ecs.get(actor, "d2legacy.monster.stats"):get("attack_rating")):equals(50)
            end),
        }),
        test.case("restore_recreates_stats_gear_and_survives_checkpoint", {
            enter_player(),
            test.step(1),
            test.submit_system({
                tick = 2,
                sequence = 2,
                kind = "system.companion.restore",
                payload = {
                    player = "alice",
                    companions = {
                        {
                            durable_id = "hireling:alice",
                            class = "Paladin",
                            alive = true,
                            name = "Ash",
                            level = 3,
                            health_raw = 20 * 256,
                            max_health_raw = 40 * 256,
                            strength = 30,
                            dexterity = 28,
                            defense = 18,
                            attack_rating = 44,
                            attack_min_raw = 256,
                            attack_max_raw = 512,
                            attack_range = 1.5,
                            items = {
                                {
                                    id = "cap",
                                    code = "cap",
                                    width = 2,
                                    height = 2,
                                    body_slots = "head",
                                    container = "equipment",
                                    slot = "head",
                                    defense = 4,
                                },
                            },
                        },
                    },
                },
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local sheet = ecs.get(actor, "d2legacy.companion")
                local stats = ecs.get(actor, "d2legacy.monster.stats")
                test.expect(sheet:get("name")):equals("Ash")
                test.expect(sheet:get("level")):equals(3)
                test.expect(sheet:get("strength")):equals(30)
                test.expect(stats:get("health")):equals(20 * 256)
                test.expect(stats:get("defense")):equals(22)
                local found = false
                for _, entity in ipairs(ecs.query({ all = { "d2legacy.item.identity" } })) do
                    local item = ecs.get(entity, "d2legacy.item.identity")
                    if item:get("id") == "cap" then
                        found = true
                        test.expect(ecs.get(entity, "d2legacy.item.placement"):get("slot")):equals("head")
                    end
                end
                test.expect(found):is_true()
                local restored
                for _, entity in ipairs(ecs.query({ all = { "d2legacy.item.identity" } })) do
                    if ecs.get(entity, "d2legacy.item.identity"):get("id") == "cap" then
                        restored = ecs.get(entity, "d2legacy.item.presentation")
                    end
                end
                test.expect(restored ~= nil):is_true()
            end),
            test.expect_checkpoint_parity(1),
        }),
        test.case("death_keeps_the_hireling_and_gold_revives_it", {
            enter_player(),
            test.step(1),
            test.submit({
                tick = 2,
                sequence = 1,
                player = "alice",
                kind = "companion.spawn",
                payload = { name = "Paladin" },
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                ecs.get(companion(), "d2legacy.monster.stats"):set("health", 0)
            end),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                test.expect(actor ~= nil):is_true()
                test.expect(ecs.get(actor, "d2legacy.companion"):get("alive")):is_false()
                test.expect(#ecs.query({ all = { "d2legacy.companion" } })):equals(1)
                local purse
                for _, entity in ipairs(ecs.query({ all = { "d2legacy.items.layout" } })) do
                    local layout = ecs.get(entity, "d2legacy.items.layout")
                    if layout:get("owner") == "alice" then
                        purse = layout
                    end
                end
                purse:set("carried_gold", 500)
            end),
            test.submit({
                tick = 4,
                sequence = 2,
                player = "alice",
                kind = "companion.revive",
                payload = {},
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local sheet = ecs.get(actor, "d2legacy.companion")
                test.expect(sheet:get("alive")):is_true()
                test.expect(ecs.get(actor, "d2legacy.monster.stats"):get("health")):equals(40 * 256)
                sheet:set("level", 6)
            end),
            test.submit({
                tick = 5,
                sequence = 3,
                player = "alice",
                kind = "companion.allocate_skill",
                payload = { skill_id = 102 },
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local found = 0
                for _, entity in ipairs(ecs.query({ all = { "d2legacy.hireling.skill" } })) do
                    local skill = ecs.get(entity, "d2legacy.hireling.skill")
                    if skill:get("owner"):id() == actor:id() and skill:get("skill_id") == 102 then
                        found = skill:get("level")
                    end
                end
                test.expect(found):equals(1)
                test.expect(ecs.get(actor, "d2legacy.monster.stats"):get("physical_min"))
                    :equals(math.floor(256 * 110 / 100))
            end),
        }),
        test.case("a_learned_attack_replaces_the_basic_swing_when_mana_allows", {
            enter_player(),
            test.step(1),
            test.submit({
                tick = 2,
                sequence = 1,
                player = "alice",
                kind = "companion.spawn",
                payload = {},
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                ecs.get(actor, "d2legacy.companion"):set("level", 13)
                ecs.get(actor, "d2legacy.companion"):set("mana", 20)
            end),
            test.submit({
                tick = 3,
                sequence = 2,
                player = "alice",
                kind = "companion.allocate_skill",
                payload = { skill_id = 96 },
            }),
            test.step(1),
            test.submit({
                tick = 4,
                sequence = 3,
                player = "alice",
                kind = "companion.allocate_skill",
                payload = { skill_id = 106 },
            }),
            test.step(1),
            test.submit({
                tick = 5,
                sequence = 4,
                player = "alice",
                kind = "companion.allocate_skill",
                payload = { skill_id = 106 },
            }),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local actor = companion()
                local position = ecs.get(actor, "d2legacy.world.position")
                ecs.get(actor, "d2legacy.companion"):set("mana", 20)
                ecs.create({
                    ["d2legacy.monster.identity"] = {
                        spawn_id = "zeal-target",
                        definition_id = "target",
                        base_id = "",
                        graphics_id = "",
                        seed = "1",
                        treasure_class = "",
                    },
                    ["d2legacy.monster.stats"] = {
                        level = 1,
                        spawn_player_count = 1,
                        health = 4096,
                        max_health = 4096,
                        defense = 0,
                        attack_rating = 0,
                        physical_min = 0,
                        physical_max = 0,
                        experience = 0,
                        drain_percent = 0,
                    },
                    ["d2legacy.monster.type_flags"] = { demon = false, low_undead = false, high_undead = false },
                    ["d2legacy.world.position"] = { x = position:get("x") + 0.5, y = position:get("y") },
                    ["d2legacy.world.location"] = { act = 1, level_id = 1 },
                    ["d2legacy.world.collider"] = { radius = 1 },
                    ["d2legacy.world.occupancy"] = { blocks_movement = true },
                    ["d2legacy.world.selectable"] = {
                        id = "monster:zeal-target",
                        kind = "hostile",
                        label = "Target",
                        owner = "",
                        radius = 1,
                        priority = 1,
                    },
                    ["d2legacy.world.stationary"] = {},
                })
            end),
            test.step(1),
            test.run(function()
                local ecs = require("engine.ecs/v1")
                local sheet = ecs.get(companion(), "d2legacy.companion")
                test.expect(sheet:get("attack_skill")):equals(106)
                test.expect(sheet:get("mana") < 20):is_true()
            end),
        }),
    },
})
