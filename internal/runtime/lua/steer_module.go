package modruntime

import (
	"github.com/gravestench/dark-magic/internal/game/steer"
	lua "github.com/yuin/gopher-lua"
)

// SteerModule exposes generic steering, target selection, and placement.
// Callers decide which goals, candidates, and slot names are legal.
func SteerModule() Module {
	return Module{
		Name: "engine.steer/v1",
		Help: documentedModule(
			"Answer generic steering, nearest-target, and free-cell questions without game policy.",
			map[string]CommandHelp{
				"steer": commandHelp(
					"engine.steer.steer(from_x, from_y, to_x, to_y, speed, stop_distance)",
					"Return velocity toward a point, or a stopped result inside the stop distance.",
				),
				"select_nearest": commandHelp(
					"engine.steer.select_nearest(targets, radius [, remembered_id])",
					"Return the remembered in-range ID, otherwise the nearest candidate.",
				),
				"place": commandHelp(
					"engine.steer.place(slots, occupied_slots, grid_width, grid_height, item_width, item_height, occupied_cells)",
					"Return the first free slot, otherwise the first free grid cell.",
				),
			},
		),
		Loader: func(state *lua.LState) int {
			module := state.SetFuncs(state.NewTable(), map[string]lua.LGFunction{
				"steer":          steerVelocity,
				"select_nearest": steerSelectNearest,
				"place":          steerPlace,
			})
			module.RawSetString("api", lua.LNumber(1))
			state.Push(module)

			return 1
		},
	}
}

func steerVelocity(state *lua.LState) int {
	vx, vy, moving := steer.Steer(
		float64(state.CheckNumber(1)),
		float64(state.CheckNumber(2)),
		float64(state.CheckNumber(3)),
		float64(state.CheckNumber(4)),
		float64(state.CheckNumber(5)),
		float64(state.CheckNumber(6)),
	)
	state.Push(lua.LNumber(vx))
	state.Push(lua.LNumber(vy))
	state.Push(lua.LBool(moving))

	return 3
}

func steerSelectNearest(state *lua.LState) int {
	remembered := ""
	if state.GetTop() >= 3 && state.Get(3) != lua.LNil {
		remembered = state.CheckString(3)
	}

	id, ok := steer.SelectNearest(steerTargets(state.CheckTable(1)), float64(state.CheckNumber(2)), remembered)
	if !ok {
		state.Push(lua.LNil)
		return 1
	}

	state.Push(lua.LString(id))

	return 1
}

func steerPlace(state *lua.LState) int {
	placement, ok := steer.Place(
		steerStrings(state.CheckTable(1)),
		steerStrings(state.CheckTable(2)),
		int(state.CheckNumber(3)),
		int(state.CheckNumber(4)),
		int(state.CheckNumber(5)),
		int(state.CheckNumber(6)),
		steerCells(state.CheckTable(7)),
	)
	if !ok {
		state.Push(lua.LNil)
		return 1
	}

	result := state.NewTable()
	result.RawSetString("kind", lua.LString(placement.Kind))
	result.RawSetString("slot", lua.LString(placement.Slot))
	result.RawSetString("x", lua.LNumber(placement.X))
	result.RawSetString("y", lua.LNumber(placement.Y))
	state.Push(result)

	return 1
}

func steerTargets(table *lua.LTable) []steer.Target {
	var targets []steer.Target

	for index := 1; index <= table.Len(); index++ {
		row, ok := table.RawGetInt(index).(*lua.LTable)
		if !ok {
			continue
		}

		id, idOK := row.RawGetString("id").(lua.LString)
		distance, distanceOK := row.RawGetString("distance").(lua.LNumber)
		if !idOK || !distanceOK {
			continue
		}

		targets = append(targets, steer.Target{ID: string(id), Distance: float64(distance)})
	}

	return targets
}

func steerStrings(table *lua.LTable) []string {
	result := make([]string, 0, table.Len())

	for index := 1; index <= table.Len(); index++ {
		value, ok := table.RawGetInt(index).(lua.LString)
		if ok {
			result = append(result, string(value))
		}
	}

	return result
}

func steerCells(table *lua.LTable) []steer.Cell {
	cells := make([]steer.Cell, 0, table.Len())

	for index := 1; index <= table.Len(); index++ {
		row, ok := table.RawGetInt(index).(*lua.LTable)
		if !ok {
			continue
		}

		cells = append(cells, steer.Cell{
			X:      int(lua.LVAsNumber(row.RawGetString("x"))),
			Y:      int(lua.LVAsNumber(row.RawGetString("y"))),
			Width:  int(lua.LVAsNumber(row.RawGetString("width"))),
			Height: int(lua.LVAsNumber(row.RawGetString("height"))),
		})
	}

	return cells
}
