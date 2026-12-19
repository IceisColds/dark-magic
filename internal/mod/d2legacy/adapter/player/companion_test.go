package player

import (
	"math"
	"testing"

	"github.com/gravestench/akara"
	gameecs "github.com/gravestench/dark-magic/internal/game/ecs"
	"github.com/gravestench/dark-magic/internal/game/simulation"
	d2save "github.com/gravestench/dark-magic/internal/mod/d2legacy/adapter/save"
)

func TestProjectCharacterKeepsSavedCompanionWhenNoneIsLive(t *testing.T) {
	snapshot := gameecs.Snapshot{
		Version: gameecs.SnapshotVersion,
		Tick:    9,
		Components: []gameecs.ComponentSnapshot{
			stringsComponent("d2legacy.player.identity", []string{"character_id", "player", "name", "class"},
				[]any{uint64(1), "character", "player", "Canonical Hero", "Amazon"}),
			intsComponent(
				"d2legacy.player.vitals",
				[]string{"health", "max_health", "mana", "max_mana", "stamina", "max_stamina", "stamina_raw", "max_stamina_raw"},
				1, 25, 30, 12, 15, 42, 84, 42*256, 84*256,
			),
			intsComponent("d2legacy.player.progress", []string{"level", "experience", "unspent_skill_points"}, 1, 7, 1234, 2),
			intsComponent("d2legacy.player.combat_stats", []string{"attack_rating", "defense"}, 1, 44, 21),
			floatsComponent("d2legacy.world.position", []string{"x", "y"}, 1, 10, 20),
			intsComponent("d2legacy.world.location", []string{"act", "level_id"}, 1, 1, 40),
		},
	}
	baseline := d2save.Character{
		ID: "character", Name: "Old", Class: "Amazon", Level: 1,
		Companions: []d2save.CompanionRecord{{
			DurableID: "hireling:player", Name: "Ash", Class: "Paladin", Level: 2, Alive: true,
			HealthRaw: 100, MaxHealthRaw: 200, AttackRange: 1.5,
		}},
	}

	result, err := ProjectCharacter("player", baseline, simulation.Checkpoint{Tick: 9, Snapshot: &snapshot})
	if err != nil {
		t.Fatal(err)
	}

	if result.Name != "Canonical Hero" || len(result.Companions) != 1 || result.Companions[0].HealthRaw != 100 {
		t.Fatalf("saved companion was not preserved: %#v", result.Companions)
	}

	result.Companions[0].HealthRaw = 0
	if baseline.Companions[0].HealthRaw != 100 {
		t.Fatal("projection aliases the saved companion")
	}
}

func TestProjectCompanionsReadsSheetAndEquipment(t *testing.T) {
	snapshot := gameecs.Snapshot{
		Version: gameecs.SnapshotVersion,
		Tick:    4,
		Components: []gameecs.ComponentSnapshot{
			companionSheet(30),
			intsComponent(
				"d2legacy.monster.stats",
				[]string{"level", "health", "max_health", "defense", "attack_rating", "physical_min", "physical_max"},
				30, 2, 20*256, 40*256, 99, 80, 999, 999,
			),
			stringsComponent("d2legacy.world.selectable", []string{"id", "kind"}, []any{uint64(30), "companion:player", "friendly"}),
			stringsComponent("d2legacy.items.layout", []string{"owner"}, []any{uint64(20), "companion:player"}),
			itemIdentity(40, 20),
			itemPlacement(40),
			intsComponent("d2legacy.item.armor", []string{"defense"}, 40, 4),
			mixedComponent(40, "d2legacy.item.melee", []mixedField{
				{"range", akara.FieldFloat64, floatValue(2)},
				{"physical_min", akara.FieldInt64, intValue(512)},
				{"physical_max", akara.FieldInt64, intValue(1024)},
				{"attack_rating", akara.FieldInt64, intValue(10)},
			}),
		},
	}

	records, found, err := ProjectCompanions("player", simulation.Checkpoint{Tick: 4, Snapshot: &snapshot})
	if err != nil || !found || len(records) != 1 {
		t.Fatalf("records=%#v found=%v err=%v", records, found, err)
	}

	got := records[0]
	if got.Name != "Ash" || got.Class != "Paladin" || !got.Alive || got.Experience != 100 ||
		got.HealthRaw != 20*256 || got.Defense != 18 || got.AttackRating != 44 || got.AttackMinRaw != 256 {
		t.Fatalf("sheet used resolved combat totals: %#v", got)
	}

	if len(got.Items) != 1 || got.Items[0].ID != "cap" || got.Items[0].Slot != "head" || got.Items[0].Defense != 4 ||
		got.Items[0].AttackMinRaw != 512 || got.Items[0].Range != 2 {
		t.Fatalf("gear = %#v", got.Items)
	}
}

func TestEntrySourceRestoresSavedCompanionAfterEntry(t *testing.T) {
	engine := gameecs.New()
	t.Cleanup(func() {
		if err := engine.Close(); err != nil {
			t.Errorf("close ECS engine: %v", err)
		}
	})

	character := d2save.Character{
		ID: "hero", Name: "Hero", Class: "Amazon", Level: 1,
		Companions: []d2save.CompanionRecord{{
			DurableID: "hireling:player", Name: "Ash", Class: "Paladin", Level: 1, Alive: true,
			HealthRaw: 256, MaxHealthRaw: 256, AttackRange: 1.5,
		}},
	}
	saves := d2save.New(character)
	if err := saves.Select("hero"); err != nil {
		t.Fatal(err)
	}

	source, err := NewEntrySourceAtLocation(engine, saves, "player", 12, 13, 100, 80, 1, 1)
	if err != nil {
		t.Fatal(err)
	}

	commands := source.Commands(1)
	if len(commands) != 2 || commands[0].Kind != EnterCommand || commands[1].Kind != RestoreCommand {
		t.Fatalf("commands = %#v", commands)
	}

	if commands[1].Authority != simulation.AuthoritySystem || commands[0].Sequence == commands[1].Sequence {
		t.Fatalf("restore command = %#v", commands[1])
	}
}

func companionSheet(entity uint64) gameecs.ComponentSnapshot {
	return mixedComponent(entity, "d2legacy.companion", []mixedField{
		{"durable_id", akara.FieldString, strValue("companion:player")},
		{"name", akara.FieldString, strValue("Ash")},
		{"class_name", akara.FieldString, strValue("Paladin")},
		{"player_id", akara.FieldString, strValue("player")},
		{"level", akara.FieldInt64, intValue(2)},
		{"experience", akara.FieldInt64, intValue(100)},
		{"alive", akara.FieldBool, boolValue(true)},
		{"strength", akara.FieldInt64, intValue(30)},
		{"dexterity", akara.FieldInt64, intValue(28)},
		{"base_defense", akara.FieldInt64, intValue(18)},
		{"base_attack_rating", akara.FieldInt64, intValue(44)},
		{"base_attack_min", akara.FieldInt64, intValue(256)},
		{"base_attack_max", akara.FieldInt64, intValue(512)},
		{"base_attack_range", akara.FieldFloat64, floatValue(1.5)},
	})
}

func itemIdentity(entity, owner uint64) gameecs.ComponentSnapshot {
	return mixedComponent(entity, "d2legacy.item.identity", []mixedField{
		{"owner", akara.FieldEntity, entityValue(owner)},
		{"id", akara.FieldString, strValue("cap")},
		{"code", akara.FieldString, strValue("cap")},
		{"width", akara.FieldInt64, intValue(2)},
		{"height", akara.FieldInt64, intValue(2)},
		{"body_slots", akara.FieldString, strValue("head")},
	})
}

func itemPlacement(entity uint64) gameecs.ComponentSnapshot {
	return mixedComponent(entity, "d2legacy.item.placement", []mixedField{
		{"container", akara.FieldString, strValue("equipment")},
		{"slot", akara.FieldString, strValue("head")},
		{"x", akara.FieldInt64, intValue(0)},
		{"y", akara.FieldInt64, intValue(0)},
		{"weapon_set", akara.FieldInt64, intValue(0)},
	})
}

type mixedField struct {
	name  string
	kind  akara.FieldKind
	value gameecs.ValueSnapshot
}

func mixedComponent(entity uint64, name string, fields []mixedField) gameecs.ComponentSnapshot {
	component := gameecs.ComponentSnapshot{Name: name, Version: 1, Instances: []gameecs.InstanceSnapshot{{Entity: entity}}}
	for _, field := range fields {
		component.Fields = append(component.Fields, gameecs.FieldSnapshot{Name: field.name, Kind: field.kind})
		component.Instances[0].Values = append(component.Instances[0].Values, field.value)
	}

	return component
}

func boolValue(value bool) gameecs.ValueSnapshot {
	return gameecs.ValueSnapshot{Bool: &value}
}

func strValue(value string) gameecs.ValueSnapshot {
	return gameecs.ValueSnapshot{String: &value}
}

func intValue(value int64) gameecs.ValueSnapshot {
	return gameecs.ValueSnapshot{Int: &value}
}

func entityValue(value uint64) gameecs.ValueSnapshot {
	return gameecs.ValueSnapshot{Entity: &value}
}

func floatValue(value float64) gameecs.ValueSnapshot {
	bits := math.Float64bits(value)
	return gameecs.ValueSnapshot{Float: &bits}
}
