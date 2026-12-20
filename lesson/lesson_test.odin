#+test
#+build darwin
package lesson

import "core:testing"
import k "../knowledge"
import a "../animation"
import ui "gekko:ui"
import gp "gekko:scene_paint"

@(test)
seek_in_compiled_explanations :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	steps:[16]k.Step
	for query in ([5]string{"正弦を説明して","Explain derivative","積分を可視化して","微分","Visualize integral"}) {
		l,e:=explain(query,nil,steps[:])
		if !testing.expect(t,e.code==.None && len(l.steps)==3) {return}
		for i in ([4]int{2,0,1,2}) {
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=2}
			testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
			testing.expect(t,sample(&c,l,l.steps[i].start_ms))
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None && c.count>=3)
			testing.expect(t,!sample(&c,l,l.total_ms))
		}
	}
	known:=[1]string{"limit"}
	short,e:=explain("微分",known[:],steps[:])
	testing.expect(t,e.code==.None && len(short.steps)==1)
	_,bad:=explain("Explain derivative and integral",nil,steps[:])
	testing.expect(t,bad.code==.UnknownText)
}

@(test)
relation_diagram :: proc(t:^testing.T) {
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	labels:[64]gp.Label
	c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
	testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
	testing.expect(t,relations(&c,k.math_catalog(),"Dependencies",1250,1500))
	_,err:=ui.commit_frame(&w)
	testing.expect(t,err==.None && c.count>6)
}

@(test)
matrix_requests_include_prerequisites_once :: proc(t:^testing.T) {
	steps:[16]k.Step
	for query in ([4]string{"matrix", "Explain matrix", "行列", "行列を説明して"}) {
		l,e:=explain(query,nil,steps[:])
		if !testing.expect(t,e.code==.None && len(l.steps)==3) {continue}
		for id,i in ([3]string{"coordinates", "basis", "matrix"}) {
			testing.expect(t,l.steps[i].topic.id==id)
			testing.expect(t,l.steps[i].start_ms==i64(i)*2000)
		}
		testing.expect(t,l.total_ms==12000)
	}
}

@(test)
matrix_known_coordinates_are_not_repeated :: proc(t:^testing.T) {
	steps:[16]k.Step
	known:=[1]string{"coordinates"}
	l,e:=explain("行列",known[:],steps[:])
	if !testing.expect(t,e.code==.None && len(l.steps)==2) {return}
	testing.expect(t,l.steps[0].topic.id=="basis" && l.steps[0].start_ms==0)
	testing.expect(t,l.steps[1].topic.id=="matrix" && l.steps[1].start_ms==2000)
	testing.expect(t,l.total_ms==10000)
}

@(test)
matrix_known_prerequisites_and_ambiguous_request :: proc(t:^testing.T) {
	steps:[16]k.Step
	known:=[2]string{"coordinates", "basis"}
	l,e:=explain("matrix",known[:],steps[:])
	if testing.expect(t,e.code==.None && len(l.steps)==1) {
		testing.expect(t,l.steps[0].topic.id=="matrix" && l.steps[0].start_ms==0)
		testing.expect(t,l.total_ms==8000)
	}
	_,bad:=explain("Explain matrix and integral",nil,steps[:])
	testing.expect(t,bad.code==.UnknownText)
}

@(test)
matrix_cue_boundaries :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	steps:[16]k.Step
	l,e:=explain("matrix",nil,steps[:])
	if !testing.expect(t,e.code==.None && l.total_ms==12000) {return}
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	for ms in ([7]i64{0,1999,2000,3999,4000,11999,12000}) {
		labels:[64]gp.Label
		c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
		testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
		testing.expect_value(t,sample(&c,l,ms),ms<12000)
		_,err:=ui.commit_frame(&w)
		testing.expect(t,err==.None)
	}
}

@(test)
matrix_cross_cue_seek_matches_direct_sample :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	for query in ([2]string{"matrix", "行列"}) {
		steps:[16]k.Step
		l,e:=explain(query,nil,steps[:])
		if !testing.expect(t,e.code==.None && len(l.steps)==3) {continue}
		times:=[7]i64{0,1999,2000,3999,4000,8000,11999}
		cues:=[7]int{0,0,1,1,2,2,2}
		commands:[7][]ui.Command
		saved_labels:[7][]gp.Label
		for ms,i in times {
			step:=[1]k.Step{l.steps[cues[i]]}
			local:=ms-step[0].start_ms
			step[0].start_ms=0
			direct:=k.Lesson{target=l.target,steps=step[:],total_ms=step[0].topic.duration_ms}
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
			testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
			testing.expect(t,sample(&c,direct,local))
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None)
			for cmd in ui.window_commands(&w) {testing.expect_value(t,cmd.clip.b,ui.Bounds{37,29,677,389})}
			commands[i]=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
			copy(commands[i],ui.window_commands(&w))
			saved_labels[i]=make([]gp.Label,c.count,context.temp_allocator)
			copy(saved_labels[i],labels[:c.count])
		}
		for i in ([8]int{6,2,5,0,3,1,4,2}) {
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
			testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
			testing.expect(t,sample(&c,l,times[i]))
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None)
			actual:=ui.window_commands(&w)
			if testing.expect(t,len(actual)==len(commands[i])) {
				for command,j in actual {testing.expect_value(t,command,commands[i][j])}
			}
			if testing.expect(t,c.count==len(saved_labels[i])) {
				for label,j in labels[:c.count] {testing.expect_value(t,label,saved_labels[i][j])}
			}
		}
		for ms in ([3]i64{0,2000,4000}) {
			labels:[1]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
			testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
			testing.expect(t,!sample(&c,l,ms) && c.failed && c.count==len(labels))
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None)
		}
	}
}

@(test)
matrix_slot_clip_restores_larger_host :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	steps:[16]k.Step
	l,e:=explain("matrix",nil,steps[:])
	if !testing.expect(t,e.code==.None && len(l.steps)==3) {return}
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	host_clip:=ui.Bounds{0,0,900,500}
	slot_clip:=ui.Bounds{37,29,677,389}
	for ms in ([3]i64{0,2000,4000}) {
		for fail in ([2]bool{false,true}) {
			labels:[64]gp.Label
			available:=labels[:]
			if fail {available=labels[:1]}
			c:=a.Canvas{window=&w,labels=available,bounds={37,29,640,360},scale=1}
			testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
			testing.expect_value(t,sample(&c,l,ms),!fail)
			testing.expect(t,ui.add_decoration(&w,{0,0,10,10},.Ordinary,a.INK)==.None)
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None)
			commands:=ui.window_commands(&w)
			if testing.expect(t,len(commands)>1) {
				for cmd in commands[:len(commands)-1] {testing.expect_value(t,cmd.clip.b,slot_clip)}
				testing.expect_value(t,commands[len(commands)-1].clip.b,host_clip)
			}
		}
	}
}
