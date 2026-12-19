package save

import (
	"fmt"
	"math"
	"strings"
)

const (
	maxCompanions          = 8
	maxCompanionItems      = 48
	maxCompanionIDLength   = 64
	maxCompanionNameLength = 24
)

// CompanionRecord is the durable sheet for one player-owned companion.
// It is a fork profile extension, not a Diablo II .d2s mercenary block.
// Health and weapon damage stay in the simulation's 8.8 raw units.
type CompanionRecord struct {
	DurableID    string           `json:"durable_id"`
	Name         string           `json:"name"`
	Class        string           `json:"class"`
	PlayerID     string           `json:"player_id,omitempty"`
	Level        int              `json:"level"`
	Experience   int              `json:"experience"`
	Alive        bool             `json:"alive"`
	Mana         int              `json:"mana"`
	MaxMana      int              `json:"max_mana"`
	ActiveAura   int              `json:"active_aura"`
	HealthRaw    int              `json:"health_raw"`
	MaxHealthRaw int              `json:"max_health_raw"`
	Strength     int              `json:"strength"`
	Dexterity    int              `json:"dexterity"`
	Defense      int              `json:"defense"`
	AttackRating int              `json:"attack_rating"`
	AttackMinRaw int              `json:"attack_min_raw"`
	AttackMaxRaw int              `json:"attack_max_raw"`
	AttackRange  float64          `json:"attack_range"`
	Items        []CompanionItem  `json:"items,omitempty"`
	Skills       []CompanionSkill `json:"skills,omitempty"`
}

// CompanionSkill is one allocated Paladin skill level on the hireling.
type CompanionSkill struct {
	ID    int `json:"id"`
	Level int `json:"level"`
}

// CompanionItem is one carried or equipped possession.
// Container is "inventory" or "equipment"; the live game still uses the shared item placement rules.
type CompanionItem struct {
	ID           string  `json:"id"`
	Code         string  `json:"code,omitempty"`
	Width        int     `json:"width"`
	Height       int     `json:"height"`
	BodySlots    string  `json:"body_slots,omitempty"`
	Container    string  `json:"container"`
	Slot         string  `json:"slot,omitempty"`
	X            int     `json:"x,omitempty"`
	Y            int     `json:"y,omitempty"`
	WeaponSet    int     `json:"weapon_set,omitempty"`
	Defense      int     `json:"defense,omitempty"`
	AttackMinRaw int     `json:"attack_min_raw,omitempty"`
	AttackMaxRaw int     `json:"attack_max_raw,omitempty"`
	AttackRating int     `json:"attack_rating,omitempty"`
	Range        float64 `json:"range,omitempty"`
}

var companionEquipmentSlots = map[string]struct{}{
	"head": {}, "neck": {}, "tors": {}, "rarm": {}, "larm": {},
	"rrin": {}, "lrin": {}, "belt": {}, "feet": {}, "glov": {},
}

// ValidateCompanions rejects a roster that cannot be restored deterministically.
// A nil or empty list is a character with no saved companion.
func ValidateCompanions(records []CompanionRecord) error {
	if len(records) > maxCompanions {
		return fmt.Errorf("%w: too many companions", ErrProfile)
	}

	seen := make(map[string]struct{}, len(records))
	for _, record := range records {
		if err := validateCompanion(record); err != nil {
			return err
		}

		if _, exists := seen[record.DurableID]; exists {
			return fmt.Errorf("%w: duplicate companion %q", ErrProfile, record.DurableID)
		}

		seen[record.DurableID] = struct{}{}
	}

	return nil
}

func validateCompanion(record CompanionRecord) error {
	if strings.TrimSpace(record.DurableID) == "" || len(record.DurableID) > maxCompanionIDLength {
		return fmt.Errorf("%w: companion ID is invalid", ErrProfile)
	}

	if len(record.Name) > maxCompanionNameLength || strings.TrimSpace(record.Class) == "" {
		return fmt.Errorf("%w: companion name is invalid", ErrProfile)
	}

	if record.Level < 1 || record.Experience < 0 || record.HealthRaw < 0 || record.MaxHealthRaw < record.HealthRaw ||
		record.Mana < 0 || record.MaxMana < record.Mana || record.ActiveAura < 0 {
		return fmt.Errorf("%w: companion vitals are invalid", ErrProfile)
	}

	if record.Strength < 0 || record.Dexterity < 0 || record.Defense < 0 || record.AttackRating < 0 {
		return fmt.Errorf("%w: companion stats are invalid", ErrProfile)
	}

	if record.AttackMinRaw < 0 || record.AttackMaxRaw < record.AttackMinRaw {
		return fmt.Errorf("%w: companion attack is invalid", ErrProfile)
	}

	if !finitePositive(record.AttackRange) {
		return fmt.Errorf("%w: companion attack range is invalid", ErrProfile)
	}

	if len(record.Items) > maxCompanionItems {
		return fmt.Errorf("%w: too many companion items", ErrProfile)
	}

	items := make(map[string]struct{}, len(record.Items))
	for _, item := range record.Items {
		if err := validateCompanionItem(item); err != nil {
			return err
		}

		if _, exists := items[item.ID]; exists {
			return fmt.Errorf("%w: duplicate companion item %q", ErrProfile, item.ID)
		}

		items[item.ID] = struct{}{}
	}

	seenSkills := make(map[int]struct{}, len(record.Skills))
	for _, skill := range record.Skills {
		if skill.ID <= 0 || skill.Level < 1 || skill.Level > 20 {
			return fmt.Errorf("%w: companion skill is invalid", ErrProfile)
		}
		if _, exists := seenSkills[skill.ID]; exists {
			return fmt.Errorf("%w: duplicate companion skill %d", ErrProfile, skill.ID)
		}
		seenSkills[skill.ID] = struct{}{}
	}

	return nil
}

func validateCompanionItem(item CompanionItem) error {
	if strings.TrimSpace(item.ID) == "" || len(item.ID) > maxCompanionIDLength || len(item.Code) > 32 {
		return fmt.Errorf("%w: companion item ID is invalid", ErrProfile)
	}

	if item.Width < 1 || item.Width > 4 || item.Height < 1 || item.Height > 4 {
		return fmt.Errorf("%w: companion item size is invalid", ErrProfile)
	}

	if item.X < 0 || item.Y < 0 || item.X > 64 || item.Y > 64 || (item.WeaponSet != 0 && item.WeaponSet != 1) {
		return fmt.Errorf("%w: companion item placement is invalid", ErrProfile)
	}

	if item.Defense < 0 || item.AttackMinRaw < 0 || item.AttackMaxRaw < item.AttackMinRaw || item.AttackRating < 0 {
		return fmt.Errorf("%w: companion item stats are invalid", ErrProfile)
	}

	if math.IsNaN(item.Range) || math.IsInf(item.Range, 0) || item.Range < 0 {
		return fmt.Errorf("%w: companion item range is invalid", ErrProfile)
	}

	switch item.Container {
	case "inventory":
		if item.Slot != "" {
			return fmt.Errorf("%w: inventory item cannot name a body slot", ErrProfile)
		}
	case "equipment":
		if _, ok := companionEquipmentSlots[item.Slot]; !ok {
			return fmt.Errorf("%w: companion equipment slot is invalid", ErrProfile)
		}
	default:
		return fmt.Errorf("%w: companion item container is invalid", ErrProfile)
	}

	return nil
}

func finitePositive(value float64) bool {
	return !math.IsNaN(value) && !math.IsInf(value, 0) && value > 0
}

func cloneCompanions(records []CompanionRecord) []CompanionRecord {
	if records == nil {
		return nil
	}

	cloned := make([]CompanionRecord, len(records))
	for index, record := range records {
		cloned[index] = record
		if record.Items != nil {
			cloned[index].Items = append([]CompanionItem(nil), record.Items...)
		}
		if record.Skills != nil {
			cloned[index].Skills = append([]CompanionSkill(nil), record.Skills...)
		}
	}

	return cloned
}
