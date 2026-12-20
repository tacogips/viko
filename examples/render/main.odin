package main

import "core:fmt"
import "core:os"
import "core:strconv"
import gp "gekko:scene_paint"
import ui "gekko:ui"
import a "../../animation"

main :: proc() {
	if !run() {
		fmt.eprintln("viko <sine|derivative|integral|all> <frames per scene> > raw.bgra")
		os.exit(1)
	}
}

run :: proc() -> bool {
	if len(os.args)!=3 {return false}
	n,parsed := strconv.parse_int(os.args[2])
	v,found := a.resolve(os.args[1])
	all := os.args[1]=="all"
	if !parsed || n<2 || n>36000 || !found && !all {return false}
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	p:gp.Painter
	if gp.init(&p,{max_quads=32768,max_labels=64})!=.None {return false}
	defer gp.destroy(&p)
	gen:u64
	for visual in a.Visual {
		if !all && v!=visual {continue}
		for i in 0..<n {
			defer free_all(context.temp_allocator)
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
			if ui.begin_frame(&w,c.bounds)!=.None {return false}
			if !a.sample(&c,visual,u64(i),u64(n-1)) {ui.abort_frame(&w);return false}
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
