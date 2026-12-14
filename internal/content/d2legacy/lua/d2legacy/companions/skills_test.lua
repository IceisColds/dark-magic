local test = require("d2legacy.tests/v1")

return test.suite({
    name = "hireling skills",
    profile = "authority",
    tier = "fast",
    cases = {
        test.case("level_one_can_learn_might_and_then_has_no_points", function(t)
            t:run(function()
                local skills = require("d2legacy.companions.skills")
                test.expect(skills.unspent(1, {})):equals(1)
                test.expect(skills.can_allocate(1, {}, 98)):is_true()
                test.expect(skills.can_allocate(1, { [98] = 1 }, 96)):is_false()
                local percent, bonus = skills.effects({ [98] = 2, [96] = 1 })
                test.expect(percent):equals(20)
                test.expect(bonus):equals(128)
            end)
        end),
        test.case("experience_raises_the_level_without_discarding_progress", function(t)
            t:run(function()
                local progression = require("d2legacy.companions.progression")
                test.expect(progression.level_for(0)):equals(1)
                test.expect(progression.level_for(99)):equals(1)
                test.expect(progression.level_for(100)):equals(2)
                test.expect(progression.level_for(100 + 200)):equals(3)
            end)
        end),
    },
})
