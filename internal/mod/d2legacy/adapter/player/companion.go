package player

import (
	"encoding/json"
	"fmt"
	"sort"

	gameecs "github.com/gravestench/dark-magic/internal/game/ecs"
	"github.com/gravestench/dark-magic/internal/game/simulation"
	d2save "github.com/gravestench/dark-magic/internal/mod/d2legacy/adapter/save"
)

// RestoreCommand reloads saved companions after the owning player enters.
// It is system authority so a client cannot mint the saved gear.
const RestoreCommand = "system.companion.restore"

// ProjectCompanions reads live companion sheets and their item homes from one
// checkpoint. found is false when that player has no living companion record,
// which leaves the previously saved list untouched.
func ProjectCompanions(playerID string, checkpoint simulation.Checkpoint) ([]d2save.CompanionRecord, bool, error) {
	if checkpoint.Snapshot == nil || playerID == "" {
		return nil, false, nil
	}

	snapshot := *checkpoint.Snapshot

	sheets, found := findComponent(snapshot, "d2legacy.companion")
	if !found {
		return nil, false, nil
	}

	var records []d2save.CompanionRecord

	for _, instance := range sheets.Instances {
		fields, ok := findInstance(sheets, instance.Entity)
		if !ok || stringField(fields, "player_id") != playerID {
			continue
		}

		record, err := companionRecord(snapshot, instance.Entity, fields)
		if err != nil {
			return nil, false, err
		}

		records = append(records, record)
	}

	sort.Slice(records, func(left, right int) bool {
		return records[left].DurableID < records[right].DurableID
	})

	if len(records) == 0 {
		return nil, false, nil
	}

	if err := d2save.ValidateCompanions(records); err != nil {
		return nil, false, err
	}

	return records, true, nil
}

func companionRecord(
	snapshot gameecs.Snapshot,
	entity uint64,
	fields map[string]gameecs.ValueSnapshot,
) (d2save.CompanionRecord, error) {
	statsComponent, found := findComponent(snapshot, "d2legacy.monster.stats")
	if !found {
		return d2save.CompanionRecord{}, fmt.Errorf("%w: companion has no combat stats", ErrHUDPlayer)
	}

	stats, found := findInstance(statsComponent, entity)
	if !found {
		return d2save.CompanionRecord{}, fmt.Errorf("%w: companion has no combat stats", ErrHUDPlayer)
	}

	selected, found := findComponent(snapshot, "d2legacy.world.selectable")
	if !found {
		return d2save.CompanionRecord{}, fmt.Errorf("%w: companion has no selectable ID", ErrHUDPlayer)
	}

	identity, found := findInstance(selected, entity)
	if !found || stringField(identity, "id") == "" {
		return d2save.CompanionRecord{}, fmt.Errorf("%w: companion has no selectable ID", ErrHUDPlayer)
	}

	record := d2save.CompanionRecord{
		DurableID:    stringField(fields, "durable_id"),
		Name:         stringField(fields, "name"),
		Class:        stringField(fields, "class_name"),
		PlayerID:     stringField(fields, "player_id"),
		Level:        int(intField(fields, "level")),
		Experience:   int(intField(fields, "experience")),
		Alive:        boolField(fields, "alive"),
		Mana:         int(intField(fields, "mana")),
		MaxMana:      int(intField(fields, "max_mana")),
		ActiveAura:   int(intField(fields, "active_aura")),
		HealthRaw:    int(intField(stats, "health")),
		MaxHealthRaw: int(intField(stats, "max_health")),
		Strength:     int(intField(fields, "strength")),
		Dexterity:    int(intField(fields, "dexterity")),
		Defense:      int(intField(fields, "base_defense")),
		AttackRating: int(intField(fields, "base_attack_rating")),
		AttackMinRaw: int(intField(fields, "base_attack_min")),
		AttackMaxRaw: int(intField(fields, "base_attack_max")),
		AttackRange:  floatField(fields, "base_attack_range"),
		Items:        companionItems(snapshot, stringField(identity, "id")),
		Skills:       companionSkills(snapshot, entity),
	}

	return record, nil
}

func companionItems(snapshot gameecs.Snapshot, ownerID string) []d2save.CompanionItem {
	layouts, found := findComponent(snapshot, "d2legacy.items.layout")
	if !found {
		return nil
	}

	var layoutEntity uint64
	layoutFound := false

	for _, instance := range layouts.Instances {
		fields, ok := findInstance(layouts, instance.Entity)
		if ok && stringField(fields, "owner") == ownerID {
			layoutEntity = instance.Entity
			layoutFound = true

			break
		}
	}

	if !layoutFound {
		return nil
	}

	identities, found := findComponent(snapshot, "d2legacy.item.identity")
	if !found {
		return nil
	}

	var items []d2save.CompanionItem

	for _, instance := range identities.Instances {
		fields, ok := findInstance(identities, instance.Entity)
		if !ok || entityField(fields, "owner") != layoutEntity {
			continue
		}

		placementComponent, placementFound := findComponent(snapshot, "d2legacy.item.placement")
		if !placementFound {
			continue
		}

		placement, placed := findInstance(placementComponent, instance.Entity)
		if !placed {
			continue
		}

		container := stringField(placement, "container")
		if container != "inventory" && container != "equipment" {
			continue
		}

		item := d2save.CompanionItem{
			ID:        stringField(fields, "id"),
			Code:      stringField(fields, "code"),
			Width:     int(intField(fields, "width")),
			Height:    int(intField(fields, "height")),
			BodySlots: stringField(fields, "body_slots"),
			Container: container,
			Slot:      stringField(placement, "slot"),
			X:         int(intField(placement, "x")),
			Y:         int(intField(placement, "y")),
			WeaponSet: int(intField(placement, "weapon_set")),
		}
		if meleeComponent, meleeFound := findComponent(snapshot, "d2legacy.item.melee"); meleeFound {
			if melee, hasMelee := findInstance(meleeComponent, instance.Entity); hasMelee {
				item.AttackMinRaw = int(intField(melee, "physical_min"))
				item.AttackMaxRaw = int(intField(melee, "physical_max"))
				item.AttackRating = int(intField(melee, "attack_rating"))
				item.Range = floatField(melee, "range")
			}
		}

		if armorComponent, armorFound := findComponent(snapshot, "d2legacy.item.armor"); armorFound {
			if armor, hasArmor := findInstance(armorComponent, instance.Entity); hasArmor {
				item.Defense = int(intField(armor, "defense"))
			}
		}

		items = append(items, item)
	}

	sort.Slice(items, func(left, right int) bool {
		return items[left].ID < items[right].ID
	})

	return items
}

func companionSkills(snapshot gameecs.Snapshot, owner uint64) []d2save.CompanionSkill {
	component, found := findComponent(snapshot, "d2legacy.hireling.skill")
	if !found {
		return nil
	}

	var skills []d2save.CompanionSkill
	for _, instance := range component.Instances {
		fields, ok := findInstance(component, instance.Entity)
		if !ok || entityField(fields, "owner") != owner || intField(fields, "level") <= 0 {
			continue
		}
		skills = append(skills, d2save.CompanionSkill{
			ID:    int(intField(fields, "skill_id")),
			Level: int(intField(fields, "level")),
		})
	}
	sort.Slice(skills, func(left, right int) bool {
		return skills[left].ID < skills[right].ID
	})
	return skills
}

// CompanionRestoreCommand encodes one trusted reload of the saved companions.
func CompanionRestoreCommand(
	player, actor string,
	companions []d2save.CompanionRecord,
	sequence, tick uint64,
) (simulation.Command, error) {
	if player == "" || actor == "" {
		return simulation.Command{}, fmt.Errorf("player: companion restore requires a player")
	}

	if err := d2save.ValidateCompanions(companions); err != nil || len(companions) == 0 {
		return simulation.Command{}, fmt.Errorf("player: companion restore requires a valid record")
	}

	payload, err := json.Marshal(struct {
		Player     string                   `json:"player"`
		Companions []d2save.CompanionRecord `json:"companions"`
	}{Player: player, Companions: companions})
	if err != nil {
		return simulation.Command{}, err
	}

	return simulation.Command{
		Tick: tick, Player: actor, Authority: simulation.AuthoritySystem,
		Sequence: sequence, Kind: RestoreCommand, Payload: payload,
	}, nil
}
