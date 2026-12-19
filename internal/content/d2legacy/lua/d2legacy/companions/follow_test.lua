local test = require("d2legacy.tests/v1")

return test.suite({
    name = "companion follow",
    profile = "authority",
    tier = "fast",
    cases = {
        test.case("straight_line_points_at_the_goal_without_a_map", function(t)
            t:run(function()
                local follow = require("d2legacy.companions.follow")
                local vx, vy, moving = follow.toward(14, 12, 10, 12, 5, 1, 1, 2.25)
                test.expect(moving):is_true()
                test.expect(vx):equals(-5)
                test.expect(vy):equals(0)
            end)
        end),
        test.case("a_path_corner_replaces_the_straight_goal", function(t)
            t:run(function()
                local collision = require("d2legacy.gameplay.collision")
                collision.set(7, {
                    find_path = function(_, from_x, from_y)
                        return { { x = from_x, y = from_y }, { x = from_x, y = from_y + 4 } }, nil
                    end,
                })
                local follow = require("d2legacy.companions.follow")
                local vx, vy, moving = follow.toward(0, 0, 10, 0, 4, 7, 1, 1)
                test.expect(moving):is_true()
                test.expect(vx):equals(0)
                test.expect(vy):equals(4)
            end)
        end),
        test.case("a_blocked_path_falls_back_to_a_straight_line", function(t)
            t:run(function()
                local collision = require("d2legacy.gameplay.collision")
                collision.set(8, {
                    find_path = function()
                        return nil, "blocked"
                    end,
                })
                local follow = require("d2legacy.companions.follow")
                local vx, _, moving = follow.toward(0, 0, 6, 0, 3, 8, 1, 1)
                test.expect(moving):is_true()
                test.expect(vx):equals(3)
            end)
        end),
    },
})
