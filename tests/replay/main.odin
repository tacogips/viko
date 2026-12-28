package main

import "core:fmt"
import "core:os"
import "core:path/slashpath"
import a "../../animation"
import q "../../quint-odin"

Scenario :: enum {
	Backward_Seek, Repeated_Seek, Past_End_Seek, Paused_Tick, End_Stop,
	Six_Second_Revisit, Forward_Stage_Seek, Backward_Stage_Seek,
}

Replay :: struct {
	transport, previous: a.Transport,
	action: a.Action,
	input: u64,
	step: int,
	visited_middle: bool,
	scenarios: bit_set[Scenario],
	actions: bit_set[a.Action],
	degrees: bit_set[0..=7],
	mutate_degree: bool,
	mismatch: Mismatch,
}

Mismatch :: enum {None, Cursor, Running, Phase, Degree}

Observables :: struct {
	cursor, phase, degree: i64,
	running: bool,
}

// lifetime: state belongs to main; Raven owns row until replay returns.
apply :: proc(state: ^Replay, row: q.Row) -> bool {
	op, _ := row["op"].(string)
	if op == "init" {
		state.transport = {duration = 10}
		return true
	}
	input, valid := q.integer(row["input"])
	if !valid || input < 0 {return false}
	action: a.Action
	switch op {
	case "tick": action = .Tick
	case "play": action = .Play
	case "pause": action = .Pause
	case "seek": action = .Seek
	case: return false
	}
	state.previous = state.transport
	state.action = action
	state.input = u64(input)
	state.step += 1
	state.transport = a.advance(state.previous, action, state.input)
	return true
}

difference :: proc(actual, expected: Observables) -> Mismatch {
	if actual.cursor != expected.cursor {return .Cursor}
	if actual.running != expected.running {return .Running}
	if actual.phase != expected.phase {return .Phase}
	if actual.degree != expected.degree {return .Degree}
	return .None
}

// lifetime: state belongs to main; Raven owns row until replay returns.
matches :: proc(state: ^Replay, row: q.Row) -> bool {
	cursor, cursor_ok := q.integer(row["cursor"])
	phase, phase_ok := q.integer(row["phase"])
	degree, degree_ok := q.integer(row["degree"])
	running, running_ok := row["running"].(bool)
	if !cursor_ok || !phase_ok || !degree_ok || !running_ok {return false}
	expected := Observables{cursor, phase, degree, running}
	if state.mutate_degree && state.step == 1 {
		if expected.degree > max(i64) - 2 {return false}
		expected.degree += 2
	}
	t := state.transport
	actual := Observables{
		cursor = i64(t.now),
		phase = i64(a.pythagoras_phase(a.progress_at(t.now, t.duration))),
		degree = i64(a.taylor_stage(t.now, t.duration)),
		running = t.running,
	}
	state.mismatch = difference(actual, expected)
	if state.mismatch != .None {
		fmt.eprintfln("step %d: %v mismatch, expected %v, got %v",
			state.step, state.mismatch, expected, actual)
		return false
	}

	if actual.degree < 0 || actual.degree > 7 {return false}
	state.degrees += {int(actual.degree)}
	if state.step == 0 {return true}
	state.actions += {state.action}
	before := state.previous
	if state.action == .Seek {
		if t.now < before.now {state.scenarios += {.Backward_Seek}}
		if t.now == before.now {state.scenarios += {.Repeated_Seek}}
		if state.input > t.duration {state.scenarios += {.Past_End_Seek}}
		old_degree := i64(a.taylor_stage(before.now, before.duration))
		if actual.degree > old_degree {state.scenarios += {.Forward_Stage_Seek}}
		if actual.degree < old_degree {state.scenarios += {.Backward_Stage_Seek}}
	}
	if state.action == .Tick {
		if !before.running {state.scenarios += {.Paused_Tick}}
		if before.running && t.now == t.duration && !t.running {state.scenarios += {.End_Stop}}
	}
	if t.now == 5 && state.visited_middle {state.scenarios += {.Six_Second_Revisit}}
	state.visited_middle |= before.now == 5
	return true
}

run :: proc(paths: []string) -> bool {
	actions, err := make(map[string]proc(^Replay, q.Row) -> bool, 5)
	if err != nil {return false}
	defer delete(actions)
	names := [?]string{"init", "tick", "play", "pause", "seek"}
	for name in names {
		_, slot, _, insert_err := map_entry(&actions, name)
		if insert_err != nil {return false}
		slot^ = apply
	}
	model := q.Model(Replay){selector = "op", actions = actions, matches = matches}
	scenarios: bit_set[Scenario]
	seen_actions: bit_set[a.Action]
	degrees: bit_set[0..=7]
	directed := false
	for path in paths {
		state: Replay
		ok := q.replay(model, &state, path)
		free_all(context.temp_allocator)
		if !ok {return false}
		scenarios += state.scenarios
		seen_actions += state.actions
		degrees += state.degrees
		if slashpath.base(path) == "directedTest.itf.json" {
			mutant := Replay{mutate_degree = true}
			mutant_accepted := q.replay(model, &mutant, path)
			free_all(context.temp_allocator)
			if mutant_accepted || mutant.step != 1 || mutant.mismatch != .Degree {
				fmt.eprintln("Directed degree mutation was not rejected at step 1")
				return false
			}
			directed = true
		}
	}
	required: bit_set[Scenario] = {
		.Backward_Seek, .Repeated_Seek, .Past_End_Seek, .Paused_Tick, .End_Stop,
		.Six_Second_Revisit, .Forward_Stage_Seek, .Backward_Stage_Seek,
	}
	if !directed || scenarios != required || seen_actions != {.Tick, .Play, .Pause, .Seek} ||
	   degrees != {1, 3, 5, 7} {
		fmt.eprintfln("Missing coverage: directed control %v, scenarios %v, actions %v, degrees %v",
			directed, required - scenarios, seen_actions, degrees)
		return false
	}
	fmt.println("Replayed", len(paths), "transport traces and rejected the directed degree mutation")
	return true
}

main :: proc() {
	if !run(os.args[1:]) {os.exit(1)}
}
