package main

import "core:fmt"
import "core:os"
import "core:strconv"
import a "../../animation"

main :: proc() {
	t := a.Transport{duration=10}
	fmt.println(t.now,t.running,a.pythagoras_phase(f64(t.now)/10))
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
		fmt.println(t.now,t.running,a.pythagoras_phase(f64(t.now)/10))
	}
}
