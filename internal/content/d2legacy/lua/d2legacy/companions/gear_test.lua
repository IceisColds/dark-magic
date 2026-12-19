local test = require("d2legacy.tests/v1")

return test.suite({
    name = "companion gear",
    profile = "authority",
    tier = "fast",
    cases = {
        test.case("an_empty_body_slot_is_preferred_over_the_backpack", function(t)
            t:run(function()
                local gear = require("d2legacy.companions.gear")
                local destination = gear.choose("larm,rarm", { "rarm" }, 4, 4, 1, 1, {})
                test.expect(destination.container):equals("equipment")
                test.expect(destination.slot):equals("larm")
            end)
        end),
        test.case("a_filled_slot_uses_the_first_free_backpack_cell", function(t)
            t:run(function()
                local gear = require("d2legacy.companions.gear")
                local destination = gear.choose("head", { "head" }, 2, 2, 1, 1, {
                    { x = 0, y = 0, width = 1, height = 1 },
                })
                test.expect(destination.container):equals("inventory")
                test.expect(destination.x):equals(1)
                test.expect(destination.y):equals(0)
            end)
        end),
        test.case("a_full_backpack_and_full_slots_decline_the_item", function(t)
            t:run(function()
                local gear = require("d2legacy.companions.gear")
                local destination = gear.choose("head", { "head" }, 1, 1, 1, 1, {
                    { x = 0, y = 0, width = 1, height = 1 },
                })
                test.expect(destination):is_nil()
            end)
        end),
    },
})
