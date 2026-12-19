package clientapp

import (
	"testing"

	"github.com/gravestench/dark-magic/internal/inputstate"
)

// The drop probe must wait for an admitted hero, press the ordinary drop key
// once, and stay busy until later frames have drawn the ground item.
func TestItemDropAcceptanceWaitsForHeroThenPressesDropOnce(t *testing.T) {
	fixture := newItemDropAcceptance()
	original := inputstate.Frame{Actions: map[string]inputstate.ActionState{"inventory": {Pressed: true}}}

	waiting := fixture.Frame(original, false)
	if waiting.Actions["debug_drop_item"].Pressed || !fixture.Busy() {
		t.Fatal("drop probe acted before a hero was present")
	}

	if !original.Actions["inventory"].Pressed || original.Actions["debug_drop_item"].Pressed {
		t.Fatal("fixture mutated the native input snapshot")
	}

	var dropped bool
	for range itemDropReadyFrames {
		frame := fixture.Frame(inputstate.Frame{}, true)
		if frame.Actions["debug_drop_item"].Pressed {
			if dropped {
				t.Fatal("fixture injected more than one drop")
			}
			dropped = true
		}
	}
	if !dropped || !fixture.Busy() {
		t.Fatal("drop probe did not press the drop key after the hero appeared")
	}

	for range itemDropSettleFrames {
		frame := fixture.Frame(inputstate.Frame{}, true)
		if frame.Actions["debug_drop_item"].Pressed {
			t.Fatal("fixture injected more than one drop")
		}
	}
	if fixture.Busy() {
		t.Fatal("drop probe stayed busy after the ground-item frames")
	}
}

func TestDisabledItemDropAcceptanceIsIdle(t *testing.T) {
	var fixture *itemDropAcceptance
	if fixture.Busy() {
		t.Fatal("a disabled drop probe reported unfinished work")
	}
}
