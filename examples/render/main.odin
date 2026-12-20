package main

import "core:fmt"
import "core:os"
import "core:strconv"
import gp "gekko:scene_paint"
import ui "gekko:ui"
import a "../../animation"
import k "../../knowledge"
import lesson "../../lesson"

main :: proc() {
	if !run() {
		fmt.eprintln("viko <sine|derivative|integral|shear|pythagoras|taylor|history|all|lesson request> <frames per scene> > raw.bgra")
		os.exit(1)
	}
}

run :: proc() -> bool {
	if len(os.args)!=3 {return false}
	n,parsed := strconv.parse_int(os.args[2])
	v,found := a.resolve(os.args[1])
	all := os.args[1]=="all"
	if !parsed || n<2 || n>36000 {return false}
	storage:[16]k.Step
	plan:k.Lesson
	history:=os.args[1]=="history"
	if os.args[1]=="ownership-check" {return ownership_capture_check()}
	if os.args[1]=="pythagoras-embedded" {return pythagoras_embedded_capture(false)}
	if os.args[1]=="taylor-foundations" {return taylor_foundations_capture()}
	if os.args[1]=="taylor-embedded" {return pythagoras_embedded_capture(true)}
	if os.args[1]=="pythagoras-slot" {return pythagoras_slot_capture()}
	if !found && !all && !history {
		program,issue:=lesson.explain(os.args[1],nil,storage[:])
		if issue.code!=.None || program.total_ms<=0 {return false}
		plan=program
	}
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	p:gp.Painter
	if gp.init(&p,{max_quads=32768,max_labels=64})!=.None {return false}
	defer gp.destroy(&p)
	gen:u64
	visuals := [3]a.Visual{.Sine, .Derivative, .Integral}
	if !all {visuals[0] = v}
	for visual, index in visuals {
		if !all && index > 0 {break}
		if !all && v!=visual {continue}
		for i in 0..<n {
			defer free_all(context.temp_allocator)
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
			if ui.begin_frame(&w,c.bounds)!=.None {return false}
			rendered:bool
			if history {
				rendered=history_frame(&c,u64(i),u64(n-1))
			} else if plan.total_ms>0 {
				rendered=lesson.sample(&c,plan,i64(i)*(plan.total_ms-1)/i64(n-1))
			} else {
				rendered=a.sample(&c,visual,u64(i),u64(n-1))
			}
			if !rendered {ui.abort_frame(&w);return false}
			_,e:=ui.commit_frame(&w)
			if e!=.None {return false}
			gen+=1
			px,err:=gp.capture(&p,{scene=&w,generation=gen,width=1280,height=720,scale=1,clear=a.BG,labels=labels[:c.count]})
			if err!=.None {fmt.eprintln(err);return false}
			defer gp.release(&px)
			data:=px.data
			for len(data)>0 {
				size,io_err:=os.write(os.stdout,data)
				if io_err!=nil || size<=0 {return false}
				data=data[size:]
			}
		}
	}
	return true
}
