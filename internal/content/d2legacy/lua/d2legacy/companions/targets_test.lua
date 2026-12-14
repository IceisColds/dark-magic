local test = require("d2legacy.tests/v1")

return test.suite({
    name = "companion targets",
    profile = "authority",
    tier = "fast",
    cases = {
        test.case("nearest_hostile_wins_until_the_remembered_one_leaves_range", function(t)
            t:run(function()
                local targets = require("d2legacy.companions.targets")
                local candidates = {
                    { id = "monster:b", distance = 2 },
                    { id = "monster:a", distance = 4 },
                    { id = "monster:far", distance = 12 },
                }
                test.expect(targets.choose(candidates, 8, "")):equals("monster:b")
                test.expect(targets.choose(candidates, 8, "monster:a")):equals("monster:a")
                test.expect(targets.choose(candidates, 8, "monster:far")):equals("monster:b")
                test.expect(targets.choose(candidates, 1, "")):is_nil()
            end)
        end),
        test.case("equal_distances_break_toward_the_smaller_id", function(t)
            t:run(function()
                local targets = require("d2legacy.companions.targets")
                local chosen = targets.choose({
                    { id = "monster:c", distance = 3 },
                    { id = "monster:a", distance = 3 },
                }, 3, "")
                test.expect(chosen):equals("monster:a")
            end)
        end),
    },
})
