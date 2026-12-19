package steer

import "testing"

func TestSteerStopsInsideRadiusAndPointsAtGoal(t *testing.T) {
	vx, vy, moving := Steer(0, 0, 3, 4, 10, 6)
	if moving || vx != 0 || vy != 0 {
		t.Fatalf("inside stop radius = %v,%v moving=%v", vx, vy, moving)
	}

	vx, vy, moving = Steer(0, 0, 3, 4, 10, 5)
	if moving || vx != 0 || vy != 0 {
		t.Fatal("distance equal to the stop radius should be stopped")
	}

	vx, vy, moving = Steer(0, 0, 10, 0, 5, 0)
	if !moving || vx != 5 || vy != 0 {
		t.Fatalf("steer = %v,%v moving=%v", vx, vy, moving)
	}

	vx, vy, moving = Steer(4, 2, 4, 2, 5, 0)
	if moving || vx != 0 || vy != 0 {
		t.Fatal("zero distance should stop")
	}

	if _, _, moving = Steer(0, 0, 1, 0, 0, 0); moving {
		t.Fatal("non-positive speed should stop")
	}

	if _, _, moving = Steer(0, 0, 1, 0, 5, -2); !moving {
		t.Fatal("negative stop distance should be treated as zero and still move")
	}
}

func TestSelectNearestRemembersAndBreaksTies(t *testing.T) {
	targets := []Target{
		{ID: "b", Distance: 1},
		{ID: "a", Distance: 3},
		{ID: "c", Distance: 3},
		{ID: "far", Distance: 9},
	}

	id, ok := SelectNearest(targets, 4, "a")
	if !ok || id != "a" {
		t.Fatalf("remembered = %q ok=%v", id, ok)
	}

	id, ok = SelectNearest(targets, 4, "far")
	if !ok || id != "b" {
		t.Fatalf("forgotten out-of-range target = %q ok=%v", id, ok)
	}

	id, ok = SelectNearest([]Target{{ID: "c", Distance: 3}, {ID: "a", Distance: 3}}, 3, "")
	if !ok || id != "a" {
		t.Fatalf("tie = %q", id)
	}

	if _, ok = SelectNearest(targets, 0.5, ""); ok {
		t.Fatal("radius excluded every candidate")
	}

	id, ok = SelectNearest([]Target{{ID: "", Distance: 0}, {ID: "ok", Distance: -1}, {ID: "ok", Distance: 1}}, 2, "")
	if !ok || id != "ok" {
		t.Fatalf("invalid candidates = %q ok=%v", id, ok)
	}
}

func TestPlacePrefersFreeSlotThenInventory(t *testing.T) {
	occupied := []Cell{{X: 0, Y: 0, Width: 1, Height: 2}}

	got, ok := Place([]string{"rarm", "larm"}, []string{"rarm"}, 4, 4, 1, 1, occupied)
	if !ok || got.Kind != "slot" || got.Slot != "larm" {
		t.Fatalf("slot = %#v ok=%v", got, ok)
	}

	got, ok = Place(nil, nil, 2, 2, 1, 1, occupied)
	if !ok || got.Kind != "grid" || got.X != 1 || got.Y != 0 {
		t.Fatalf("grid = %#v ok=%v", got, ok)
	}

	if _, ok = Place(nil, nil, 2, 2, 2, 2, []Cell{{X: 0, Y: 0, Width: 2, Height: 2}}); ok {
		t.Fatal("full grid was accepted")
	}

	if _, ok = Place([]string{""}, nil, 0, 0, 1, 1, nil); ok {
		t.Fatal("unsized grid was accepted")
	}

	if _, ok = Place([]string{"head"}, nil, 4, 4, 0, 1, nil); ok {
		t.Fatal("zero-size item was accepted")
	}
}
