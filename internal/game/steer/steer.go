// Package steer holds generic movement and placement helpers.
//
// Diablo rules stay in d2legacy Lua: which unit is hostile, when a companion
// should follow instead of attack, and which body locations an item may use.
// This package only answers the numeric questions those rules ask.
package steer

import "math"

// Target is one already-eligible candidate. The caller decides eligibility.
type Target struct {
	ID       string
	Distance float64
}

// Cell is an occupied rectangle on a grid whose origin is the minimum corner.
type Cell struct {
	X, Y, Width, Height int
}

// Placement is a free slot or a free grid origin. Kind is "slot" or "grid".
type Placement struct {
	Kind string
	Slot string
	X, Y int
}

// Steer returns a velocity of length speed toward the goal.
// Movement stops once the goal is within stopDistance, including equality.
// Non-finite input and non-positive speed produce a stopped result.
func Steer(fromX, fromY, toX, toY, speed, stopDistance float64) (float64, float64, bool) {
	if !finite(speed) || speed <= 0 || !finite(fromX) || !finite(fromY) || !finite(toX) || !finite(toY) {
		return 0, 0, false
	}

	if !finite(stopDistance) || stopDistance < 0 {
		stopDistance = 0
	}

	dx, dy := toX-fromX, toY-fromY
	distance := math.Hypot(dx, dy)
	if distance == 0 || distance <= stopDistance {
		return 0, 0, false
	}

	scale := speed / distance

	return dx * scale, dy * scale, true
}

// SelectNearest keeps the remembered ID while it remains inside radius.
// Otherwise it returns the closest candidate, breaking ties by smaller ID.
// Distance equal to radius is still inside. Invalid candidates are ignored.
func SelectNearest(targets []Target, radius float64, remembered string) (string, bool) {
	if !finite(radius) || radius < 0 {
		return "", false
	}

	bestID := ""
	bestDistance := 0.0
	found := false

	for _, target := range targets {
		if target.ID == "" || !finite(target.Distance) || target.Distance < 0 || target.Distance > radius {
			continue
		}

		if remembered != "" && target.ID == remembered {
			return target.ID, true
		}

		if !found || target.Distance < bestDistance || (target.Distance == bestDistance && target.ID < bestID) {
			bestID = target.ID
			bestDistance = target.Distance
			found = true
		}
	}

	return bestID, found
}

// Place prefers the first unused name in slots, then the first free grid cell.
// Grid search is row-major from the minimum corner. An item that fits nowhere
// returns false. Slot names and grid size are supplied by the caller.
func Place(
	slots, occupiedSlots []string,
	gridWidth, gridHeight, itemWidth, itemHeight int,
	occupied []Cell,
) (Placement, bool) {
	if itemWidth <= 0 || itemHeight <= 0 {
		return Placement{}, false
	}

	taken := make(map[string]struct{}, len(occupiedSlots))
	for _, slot := range occupiedSlots {
		if slot != "" {
			taken[slot] = struct{}{}
		}
	}

	for _, slot := range slots {
		if slot == "" {
			continue
		}

		if _, used := taken[slot]; used {
			continue
		}

		return Placement{Kind: "slot", Slot: slot}, true
	}

	if gridWidth <= 0 || gridHeight <= 0 || itemWidth > gridWidth || itemHeight > gridHeight {
		return Placement{}, false
	}

	for y := 0; y <= gridHeight-itemHeight; y++ {
		for x := 0; x <= gridWidth-itemWidth; x++ {
			if !overlaps(x, y, itemWidth, itemHeight, occupied) {
				return Placement{Kind: "grid", X: x, Y: y}, true
			}
		}
	}

	return Placement{}, false
}

func overlaps(x, y, width, height int, occupied []Cell) bool {
	for _, cell := range occupied {
		if cell.Width <= 0 || cell.Height <= 0 {
			continue
		}

		if x < cell.X+cell.Width && cell.X < x+width && y < cell.Y+cell.Height && cell.Y < y+height {
			return true
		}
	}

	return false
}

func finite(value float64) bool {
	return !math.IsNaN(value) && !math.IsInf(value, 0)
}
