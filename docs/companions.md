# Paladin hireling

This fork's companion is a Paladin mercenary. It uses the owned-unit category `hireable`, so it occupies the single mercenary slot. It is not a verified Diablo II hireling: hiring gold, Act NPCs, and the `.d2s` mercenary block are not implemented. The behavior below is the fork's minimal merc.

## What you can do

From Combat Lab, or any development scene that already admits a player:

```sh
make play-combat-lab
```

- **F7** hires the Paladin beside you. A second press does nothing while that merc exists, including while it is dead.
- **F9** opens the merc screen: every body slot, a 10 by 4 backpack beside the panel, skill buttons, and Revive.
- **F8** still gives the nearest dropped item if it is within pickup range. Drops closer to the merc than to you are picked up on their own. A free body slot is filled before the backpack.
- The body is the Paladin player composite (`PA`), including equipped weapon and armor layers when those items carry a composite recipe.
- It follows, leashes, and melee-attacks hostiles. Might, once learned, stays active and raises its physical damage. Sacrifice adds flat damage to that same attack.
- Level 1 starts with one skill point. Each attack request grants 1 experience. Every `100 * current level` experience raises the level and grants another point.
- **Revive** on the merc screen costs `level * 100` of the player's carried gold. Death keeps the entity, gear, skills, and saved record. The body is hidden until revived.
- Quit the client to write the local profile. The next launch restores class, level, experience, skills, stats, equipment, backpack, and alive/dead.

The profile field is `characters[].companions`. One record is the merc.

## Hook points

| Concern | Where |
| --- | --- |
| Follow, leash, pickup, Might and Sacrifice numbers | `lua/d2legacy/companions/` |
| Spawn, give, item move, skill point, revive | `commands/companion.lua` |
| Gear projection and per-tick behavior | `systems/companion.lua` |
| Death keeps the merc instead of a normal corpse | `systems/monster_death.lua` |
| Merc screen | `overlays/hireling.lua` |
| Paladin drawing | `gameplay/world.lua` `hireling_snapshots`, `screens/game_world.lua` |
| Steering math | `internal/game/steer`, `engine.steer/v1` |
| Saved sheet, items, and skills | `adapter/save.CompanionRecord`, projected in `adapter/player` |

Lua decides policy. Go stores generic steering and the durable record.

## Gaps

- No town hireling NPC and no Kashya dialogue. F7 hires; F9 revives for gold.
- The skill tree is two Paladin skills, not Skills.txt. Might does not buff the player. There is no mana cost.
- Kill experience is not granted yet. Level changes when `experience` crosses the threshold.
- The original four-slot `hireling` container is not what this screen edits. Equipment uses the shared `equipment` container so every body slot and the player composite stay consistent. The backpack uses `inventory` on the merc's own layout.
- Dead mercs are not drawn. A Paladin death animation was not wired.
- The graphical client was not exercised here. F9's panel needs game art; headless tests cover the commands the buttons submit.
