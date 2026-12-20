package main

import "core:fmt"
import "core:os"
import "core:strconv"
import a "../../animation"

// Report only production observables; the caller supplies actions, never states.
report :: proc(t: a.Transport) {
	degree := a.taylor_stage(t.now, t.duration)
	fmt.println(t.now, t.running, a.pythagoras_phase(f64(t.now)/f64(t.duration)), degree)
}

main :: proc() {
	t := a.Transport{duration=10}
	report(t)
	if len(os.args)%2!=1 {os.exit(2)}
	for i:=1;i<len(os.args);i+=2 {
		n,ok:=strconv.parse_int(os.args[i+1])
		if !ok || n<0 {os.exit(2)}
		action:a.Action
		switch os.args[i] {
		case "tick": action=.Tick
		case "play": action=.Play
		case "pause": action=.Pause
		case "seek": action=.Seek
		case: os.exit(2)
		}
		t=a.advance(t,action,u64(n))
		report(t)
	}
}
