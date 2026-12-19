package clientapp

import "github.com/gravestench/dark-magic/internal/inputstate"

const (
	// itemDropReadyFrames lets combat lab bind the hero and publish the fixture
	// pack before the probe presses the ordinary drop key.
	itemDropReadyFrames = 60
	// itemDropSettleFrames keeps capture waiting until the dropped item has been
	// through several ground-item updates, which is the frame that closed the client.
	itemDropSettleFrames = 30
)

// itemDropAcceptance is a development-only black-box probe. It presses the
// ordinary drop action once, then waits so presentation can draw the ground
// item. It cannot submit a command or change ECS state.
type itemDropAcceptance struct {
	readyFrames  int
	settleFrames int
	dropped      bool
	done         bool
}

func newItemDropAcceptance() *itemDropAcceptance {
	return &itemDropAcceptance{}
}

// Frame injects one drop-key press after the hero exists, then idles.
func (fixture *itemDropAcceptance) Frame(
	frame inputstate.Frame,
	playerPresent bool,
) inputstate.Frame {
	if fixture == nil || fixture.done || !playerPresent {
		return frame
	}

	if !fixture.dropped {
		fixture.readyFrames++
		if fixture.readyFrames < itemDropReadyFrames {
			return frame
		}

		fixture.dropped = true
		frame.Actions = cloneActions(frame.Actions)
		frame.Actions["debug_drop_item"] = inputstate.ActionState{Pressed: true, Down: true}

		return frame
	}

	fixture.settleFrames++
	fixture.done = fixture.settleFrames >= itemDropSettleFrames

	return frame
}

// Busy reports whether capture must keep waiting for the injected drop to settle.
func (fixture *itemDropAcceptance) Busy() bool { return fixture != nil && !fixture.done }
