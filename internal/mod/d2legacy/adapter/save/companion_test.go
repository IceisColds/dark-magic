package save

import (
	"bytes"
	"testing"
)

func sampleCompanion() CompanionRecord {
	return CompanionRecord{
		DurableID: "hireling:hero", Name: "Ash", Class: "Paladin", PlayerID: "local-player", Level: 2, Alive: true,
		HealthRaw: 20 * 256, MaxHealthRaw: 40 * 256, Strength: 30, Dexterity: 28,
		Defense: 18, AttackRating: 44, AttackMinRaw: 256, AttackMaxRaw: 512, AttackRange: 1.5,
		Items: []CompanionItem{
			{
				ID: "cap", Code: "cap", Width: 2, Height: 2, BodySlots: "head",
				Container: "equipment", Slot: "head", Defense: 4,
			},
			{ID: "potion", Code: "hp1", Width: 1, Height: 1, Container: "inventory", X: 1, Y: 2},
		},
		Skills:     []CompanionSkill{{ID: 98, Level: 1}, {ID: 106, Level: 2}},
		Mana:       12,
		MaxMana:    25,
		ActiveAura: 98,
	}
}

func TestCompanionProfileRoundTripPreservesGearAndStats(t *testing.T) {
	record := sampleCompanion()
	store := New(Character{ID: "hero", Name: "Hero", Class: "Amazon", Level: 1, Companions: []CompanionRecord{record}})
	if err := store.Select("hero"); err != nil {
		t.Fatal(err)
	}

	var encoded bytes.Buffer
	if err := EncodeProfile(&encoded, store.Profile()); err != nil {
		t.Fatal(err)
	}

	profile, err := DecodeProfile(&encoded)
	if err != nil {
		t.Fatal(err)
	}

	restored, err := NewFromProfile(profile)
	if err != nil {
		t.Fatal(err)
	}

	selected, ok := restored.Selected()
	if !ok || len(selected.Companions) != 1 {
		t.Fatalf("restored companions = %#v", selected.Companions)
	}

	got := selected.Companions[0]
	if got.Name != "Ash" || got.HealthRaw != 20*256 || got.Strength != 30 || got.AttackRange != 1.5 {
		t.Fatalf("restored sheet = %#v", got)
	}

	if len(got.Items) != 2 || got.Items[0].Slot != "head" || got.Items[1].Container != "inventory" || got.Items[1].X != 1 {
		t.Fatalf("restored gear = %#v", got.Items)
	}
	if got.Class != "Paladin" || !got.Alive || len(got.Skills) != 2 || got.Skills[1].ID != 106 || got.Mana != 12 || got.ActiveAura != 98 {
		t.Fatalf("restored hireling progress = %#v", got)
	}

	got.Items[0].Defense = 0
	if current, _ := restored.Selected(); current.Companions[0].Items[0].Defense != 4 {
		t.Fatal("restored companion aliases stored gear")
	}
}

func TestCompanionProfileRejectsInvalidGear(t *testing.T) {
	record := sampleCompanion()
	record.Items[0].Container = "stash"
	profile := Profile{Version: ProfileVersion, Characters: []Character{{
		ID: "hero", Name: "Hero", Companions: []CompanionRecord{record},
	}}, Selected: "hero"}

	var encoded bytes.Buffer
	if err := EncodeProfile(&encoded, profile); err == nil {
		t.Fatal("invalid companion container was encoded")
	}
}
