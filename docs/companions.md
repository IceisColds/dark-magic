# Paladin hireling

This fork's companion is a Paladin mercenary. It uses the owned-unit category `hireable`, so it occupies the single mercenary slot. It is not a verified Diablo II hireling: hiring gold, Act NPCs, and the `.d2s` mercenary block are not implemented. The behavior below is the fork's minimal merc.

## What you can do

From Combat Lab, or any development scene that already admits a player:

```sh
make play-combat-lab
```

- **F7** hires the Paladin beside you. A second press does nothing while that merc exists, including while it is dead.
- **F9** opens the merc screen: every body slot, a 10 by 4 backpack, the three Paladin skill tabs, and Revive. Helm, armor, weapon, and shield use the `Inventory.txt` Hireling wells on `NpcInv.dc6`. The other body slots sit in a row under that panel. The lower panel shows life, mana, strength, dexterity, damage, attack rating, and defense. Each skill tab shows one page, placed by `SkillRow` and `SkillColumn`, with the `PaSkillicon` frame from `IconCel` and the skill name under that icon. The backpack sits under that tree.
- **F8** still gives the nearest dropped item if it is within pickup range. Drops closer to the merc than to you are picked up on their own. A free body slot is filled before the backpack.
- The lab pack already holds a short sword, a cap, quilted armor, and a buckler when those rows exist in the game data, plus a healing potion. Close the merc screen first. **I** opens your inventory. Click an item, then click the ground beside your character: that click sends `item.move` into the `world` container. The item lands at the cursor, pulled back to 3 subtiles from you if the click is farther. **F10** does the same at your feet for the cursor item, or for the first backpack item if your hands are empty. Then **F8**, or walk the Paladin onto the drop.
- To repeat that drop without clicking, run `make test-combat-lab-drop-loop`. It reruns the drop suites, then, when `MPQ_DIRECTORY` is set, launches Combat Lab, presses F10 after the hero appears, and fails if the client exits. `COMBAT_LAB_DROP_LOOPS` sets the pass count. Without game data, the windowed half is skipped and the headless suites still run.
- The body is the Paladin player composite (`PA`), including equipped weapon and armor layers when those items carry a composite recipe. Body armor uses the light, medium, or heavy class from `armor.txt`. Helmets and shields use Armor.txt `alternategfx`. Weapons use Weapons.txt `alternateGfx`. A short sword is component `5`, the right-hand layer, so the equipped recipe is `RH=SSD`. A COF layer asks for its own weapon-class suffix first. Paladin sword art ships only as `1HS`, so a missing layer file falls through to the equipped weapon class. A restored hireling rebuilds that recipe from the saved item code.
- It follows, leashes, and attacks. The skill list is every `charclass=pal` row in `skills.txt`, placed by `skilldesc.txt` `SkillPage` / `SkillRow` / `SkillColumn`. Prerequisites are `reqskill1`–`reqskill3`. The next point requires hireling level at least `reqlevel` plus points already in that skill, and hard points stop at `maxlvl` or 20. One unspent point is granted per level, including level 1.
- The highest-level offensive aura stays active. `companion.select_aura` pins another learned offensive aura. The highest-level combat attack (Zeal, Smite, Holy Bolt, Blessed Hammer, and the rest of that tab) replaces the basic swing when mana can pay `mana` + `lvlmana`. Otherwise it swings for free. Each attack also grants 1 experience. The next level costs `100 * current level`.
- Mana is a hireling pool. Maximum is `15 + 5 * level`, and 1 point returns each think. That is not the Paladin energy formula.
- **Revive** on the merc screen costs `level * 100` of the player's carried gold. Death keeps the entity, gear, skills, and saved record. The body is hidden until revived.
- Quit the client to write the local profile. The next launch restores class, level, experience, skills, stats, equipment, backpack, and alive/dead.

The profile field is `characters[].companions`. One record is the merc.

## Hook points

| Concern | Where |
| --- | --- |
| Follow, leash, pickup, skill tree and stand-in effects | `lua/d2legacy/companions/` |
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
- Skill *effects* are stand-ins. The tree, prerequisites, and saved levels are real.
  - Combat attacks (Sacrifice, Smite, Holy Bolt, Zeal, Charge, Vengeance, Blessed Hammer, Conversion, Fist of the Heavens) spend mana and add flat damage. They do not fire missiles, stun, charge, or convert.
  - Holy Shield is learned as a combat-tab aura and only adds the defensive stand-in.
  - Offensive auras (Might through Conviction) add 10% physical damage per level on the hireling. They do not buff the player or pulse.
  - Defensive auras (Prayer through Salvation) add 2 defense per level. They do not heal, resist, redeem, or meditate.
- Experience comes from attacks, not from kills.
- The original four-slot `hireling` container is not what this screen edits. Equipment uses the shared `equipment` container so every body slot and the player composite stay consistent. The backpack uses `inventory` on the merc's own layout.
- Dead mercs are not drawn. A Paladin death animation was not wired.
- Resistances are not on the merc panel. This hireling has no resist component, so the panel shows life, mana, strength, dexterity, damage, attack rating, and defense.
- The graphical client was not exercised here. F9's panel needs game art; headless tests cover the commands the buttons submit.
- Dragging from your inventory onto the merc panel is not wired. The two packs have different owners, and the merc screen does not pass the click through. Drop the item, then use F8 or let the Paladin pick it up.
