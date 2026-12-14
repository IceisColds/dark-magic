# Companions

This is a fork feature for one persistent companion. It is not an implementation of Diablo II hirelings. Hireling research stays in [HIRELINGS_AND_OWNED_UNITS.md](research/HIRELINGS_AND_OWNED_UNITS.md); that work should keep the owned-unit category `hireable`. Companions use the category `companion` so the two can exist side by side later.

## Decisions

- There is no GitHub issue for this slice. The fork owner asked for a first companion and for the work to proceed without waiting.
- The Superpowers plugin is not installed in this environment. The change still follows the repository split: Lua decides policy, Go stores generic mechanisms and durable records.
- One living companion is a policy cap (`companions/policy.lua`, `max_active`). The save record is a list so a later slice can raise the cap without a new file format.
- The companion is an ordinary friendly unit with monster combat stats, a melee profile, and an owned-unit relation. It does not use monster AI, because that AI selects players.
- Appearance uses the Fallen token `FA` so the combat lab can draw a body. It is a placeholder, not a hireling graphic.
- Strength and dexterity are stored and restored. They do not yet change attack rating. Skills are not granted.
- While a level exposes `find_path` on its collision map, steering aims at the next path corner. Headless sessions and a failed search use a straight line. The existing velocity integrator still rejects a step that enters blocked collision. That integrator is the engine path check; this slice does not add a second movement system.
- If the owner is farther than the leash, or on another act or level, the companion is placed beside the owner. `warp_with_owner` is recorded on the relationship, but the real zone-transition follower is not implemented.
- A dropped item is picked up when it is within the companion's pickup radius and closer to the companion than to the player. F8 gives the nearest in-range item even when the player is closer. A free body slot is filled before the 4×4 backpack. There is no companion paper-doll UI.
- The local player profile stores the companion. This is not a `.d2s` mercenary section. The profile did not previously store item inventories; the companion list is the minimal extension that round-trips sheet, gear, and raw health.
- A checkpoint with no living companion leaves the saved list alone. Quitting before the first simulation tick therefore cannot erase a companion that has not been restored. In-session death does not clear the saved record either; the next load restores the last living snapshot.

## Hook points

| Concern | Owner | Where |
| --- | --- | --- |
| Who to follow, who is hostile, when to equip | Lua policy | `internal/content/d2legacy/lua/d2legacy/companions/` |
| Spawn, give, and restore commands | Lua commands | `commands/companion.lua` |
| Per-tick gear projection and behavior | Lua systems | `systems/companion.lua` |
| Owned-unit relation, melee resolution, item homes | Existing Lua | `owned_unit`, `systems/melee.lua`, `items/placement.lua` |
| Steering, nearest candidate, free cell | Go mechanism | `internal/game/steer`, exposed as `engine.steer/v1` |
| Movement and collision rejection | Existing Go | `internal/game/world/velocity_movement.go` |
| Path query when a map is loaded | Existing Go | `engine.world/v1` `find_path` |
| Durable sheet and gear | Go profile | `adapter/save.CompanionRecord`, projected by `adapter/player.ProjectCompanions` |
| Reload on entry | Go command | `system.companion.restore`, emitted by `EntrySource` after player entry |

Live health uses monster stats in 8.8 raw units, the same scale as other monsters. The saved `health_raw` field is that value, not a whole hit-point count. Base defense and attack numbers live on `d2legacy.companion` so an equipped weapon does not get written back into the base and applied twice on the next load.

## How it extends

- Multiple companions: raise `max_active` and keep using `policy.durable_id(player, index)`. The restore command already walks a sorted list and stops at the cap.
- Skills: add a companion skill list component and a system that queues the existing cast path. Do not put skill formulas in Go.
- Smarter AI: replace `targets.choose` and the follow/chase/attack branch in `systems/companion.lua`. Keep the result as a velocity plus an optional `basic_attack_request` so melee resolution stays shared.
- Hirelings: do not overload `category = "companion"`. A verified hireling should be its own owned-unit category and its own durable record when that research is implemented.

## How to try it

From a development scene that already admits a player, including Combat Lab:

```sh
make play-combat-lab
```

- **F7** spawns the companion next to you. A second press does nothing while it is alive.
- **F8** gives it the nearest dropped item within pickup range. A weapon or armor piece with a free body slot is equipped; anything else goes into its backpack.
- Drop an item at its feet and it can pick the item up on its own when it is closer to the item than you are.
- It walks toward you when you move away, teleports beside you if you get too far, and attacks a hostile that enters its reach.
- Quit the client so the offline profile is written. The next launch restores the companion's name, raw health, base stats, and items.

The profile field is `characters[].companions`. There is no in-game panel for its backpack yet.
