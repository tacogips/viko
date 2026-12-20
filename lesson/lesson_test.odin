#+test
#+build darwin
package lesson

import "core:testing"
import "core:mem"
import k "../knowledge"
import a "../animation"
import ui "gekko:ui"
import gp "gekko:scene_paint"

Lesson_Fault :: struct {backing:mem.Allocator, fail:bool, attempts, rejected, allocations:int}
lesson_fault_alloc :: proc(data:rawptr, mode:mem.Allocator_Mode, size,alignment:int, old_memory:rawptr, old_size:int, loc := #caller_location) -> ([]byte,mem.Allocator_Error) {
 f:=(^Lesson_Fault)(data)
 #partial switch mode {
 case .Alloc,.Alloc_Non_Zeroed,.Resize,.Resize_Non_Zeroed:
  f.allocations+=1
  if f.fail {f.attempts+=1; if f.attempts>1 {f.rejected+=1; return nil,.Out_Of_Memory}}
 }
 return f.backing.procedure(f.backing.data,mode,size,alignment,old_memory,old_size,loc)
}

@(test)
coordinates_allocation_rollback :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 track:mem.Tracking_Allocator
 mem.tracking_allocator_init(&track,context.allocator)
 defer mem.tracking_allocator_destroy(&track)
 fault:=Lesson_Fault{backing=mem.tracking_allocator(&track)}
 w:ui.Window
 ui.window_init(&w,mem.Allocator{procedure=lesson_fault_alloc,data=&fault})
 steps:[16]k.Step
 lesson,issue:=explain("coordinates",nil,steps[:])
 if !testing.expect(t,issue.code==.None) {ui.window_close(&w); return}
 labels:[64]gp.Label
 labels[0].text="host"
 c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,lesson,0))
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 previous:=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
 copy(previous,ui.window_commands(&w))
 expected:=make([]gp.Label,c.count,context.temp_allocator)
 copy(expected,labels[:c.count])
 labels[4].text="tail sentinel"
 c.count=1
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,ui.push_clip(&w,c.bounds)==.None)
 testing.expect(t,ui.pop_clip(&w)==.None)
 fault.fail=true
 testing.expect(t,!sample(&c,lesson,0))
 testing.expect(t,fault.rejected>0 && c.failed && c.count==4)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,labels[4].text,"tail sentinel")
 for i in 1..<4 {testing.expect_value(t,labels[i],expected[i])}
 testing.expect(t,ui.pop_clip(&w)==.Allocation_Failed)
 ui.abort_frame(&w)
 actual:=ui.window_commands(&w)
 if testing.expect(t,len(actual)==len(previous)) {for cmd,i in actual {testing.expect_value(t,cmd,previous[i])}}
 fault.fail=false
 c.count=1
 c.failed=false
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,lesson,0))
 _,err=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 actual=ui.window_commands(&w)
 if testing.expect(t,len(actual)==len(previous)) {for cmd,i in actual {testing.expect_value(t,cmd,previous[i])}}
 if testing.expect(t,c.count==len(expected)) {for item,i in labels[:c.count] {testing.expect_value(t,item,expected[i])}}
 ui.window_close(&w)
 testing.expect_value(t,len(track.allocation_map),0)
}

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

@(test)
relation_nested_clip_and_completion :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	for scale in ([2]f32{1,2}) {
		completed_commands: []ui.Command
		completed_labels: []gp.Label
		for ms in ([2]u64{1500,3000}) {
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=scale}
			testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
			testing.expect(t,ui.push_clip(&w,{0,0,400,200})==.None)
			testing.expect(t,relations(&c,k.math_catalog(),"Relations",ms,1500))
			testing.expect(t,ui.add_decoration(&w,{100,80,10,10},.Ordinary,a.INK)==.None)
			testing.expect(t,ui.pop_clip(&w)==.None)
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None)
			commands:=ui.window_commands(&w)
			if ms == 1500 {
				completed_commands = make([]ui.Command, len(commands), context.temp_allocator)
				copy(completed_commands, commands)
				completed_labels = make([]gp.Label, c.count, context.temp_allocator)
				copy(completed_labels, labels[:c.count])
			} else {
				if testing.expect(t, len(commands) == len(completed_commands)) {
					for cmd, i in commands {testing.expect_value(t, cmd, completed_commands[i])}
				}
				if testing.expect(t, c.count == len(completed_labels)) {
					for label, i in labels[:c.count] {testing.expect_value(t, label, completed_labels[i])}
				}
			}
			if testing.expect(t,len(commands)>1) {
				for cmd in commands[:len(commands)-1] {testing.expect_value(t,cmd.clip.b,ui.Bounds{37,29,400,200})}
				testing.expect_value(t,commands[len(commands)-1].clip.b,ui.Bounds{0,0,400,200})
			}
		}
	}
}

@(test)
relation_rejects_bad_diagrams :: proc(t:^testing.T) {
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	labels:[64]gp.Label
	labels[0].text="host"
 labels[1].text="sentinel"
 c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=2}
	topics:=[8]k.Topic{{id="a"},{id="b"},{id="c"},{id="d"},{id="e"},{id="f"},{id="g"},{id="h"}}
	edges:[13]k.Edge
	for &edge in edges {edge={from="a",to="b",kind=.Requires}}
	testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
 testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
	testing.expect(t,!relations(&c,{topics=topics[:1]},"",0,1))
	testing.expect(t,!relations(&c,{topics=topics[:]},"",0,1))
	testing.expect(t,!relations(&c,{topics=topics[:2],edges=edges[:]},"",0,1))
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,0))
	topics[1].id="a"
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,1))
	topics[1].id=""
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,1))
	topics[1].id="b"
	for edge in ([3]k.Edge{{from="a",to="missing"},{from="a",to="a"},{from="a",to="b",kind=k.Relation(99)}}) {
		one:=[1]k.Edge{edge}
		testing.expect(t,!relations(&c,{topics=topics[:2],edges=one[:]},"",0,1))
	}
	c.scale=0
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,1))
	c.scale=32
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,1))
	c.scale=2
	c.bounds={37,29,0,360}
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,1))
	c.bounds={37,29,640,0}
	testing.expect(t,!relations(&c,{topics=topics[:2]},"",0,1))
	testing.expect(t,c.count==1 && !c.failed)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,labels[1].text,"sentinel")
 testing.expect(t,ui.add_decoration(&w,{5,6,7,8},.Ordinary,a.INK)==.None)
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 commands:=ui.window_commands(&w)
 if testing.expect(t,len(commands)==2) {
  testing.expect_value(t,commands[0].rect,ui.Rect{1,2,3,4})
  testing.expect_value(t,commands[1].rect,ui.Rect{5,6,7,8})
  for cmd in commands {testing.expect_value(t,cmd.clip.b,ui.Bounds{0,0,900,500})}
 }
}

@(test)
public_sample_preflight_preserves_host_and_recovers :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 labels:[64]gp.Label
 labels[0].text="host prefix"
 labels[63].text="tail sentinel"
 labels[1].text="first sentinel"
 c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=1}
 steps:[16]k.Step
 lesson,issue:=explain("matrix",nil,steps[:])
 if !testing.expect(t,issue.code==.None) {return}
 host:=ui.Rect{0,0,900,500}
 testing.expect(t,ui.begin_frame(&w,host)==.None)
 testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
 testing.expect(t,ui.add_decoration(&w,{5,6,7,8},.Ordinary,a.INK)==.None)
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 reference:=make([]ui.Command,len(ui.window_commands(&w)))
 defer delete(reference)
 copy(reference,ui.window_commands(&w))
 for case_id in 0..<14 {
  testing.expect(t,ui.begin_frame(&w,host)==.None)
  testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
  bad:=c
  bad_lesson:=lesson
  bad_steps:[1]k.Step
  bad_steps[0]=lesson.steps[0]
  bad_lesson.steps=bad_steps[:]
  switch case_id {
  case 0: bad.scale=0
  case 1: bad.bounds.width=0
  case 2: bad.count=-1
  case 3: bad.failed=true
  case 4: bad_steps[0].topic.visual_id="unknown"
  case 5: bad_steps[0].start_ms=-1
  case 6: bad_steps[0].topic.duration_ms=0
  case 7: bad.scale=32
  case 8: bad.count=len(labels)+1
  case 9: bad_steps[0].start_ms=1
  case 10: bad_steps[0].topic.duration_ms=1
  case 11: bad.bounds={3e38,29,3e38,360}
  case 12: bad.bounds.width=-1
  case 13: bad_steps[0].start_ms=10
  }
  seek:=i64(1) if case_id==10 else i64(5) if case_id==13 else i64(0)
  testing.expect(t,!sample(&bad,bad_lesson,seek))
  testing.expect_value(t,bad.count,(-1 if case_id==2 else len(labels)+1 if case_id==8 else c.count))
  testing.expect_value(t,bad.failed,case_id==3)
  testing.expect_value(t,labels[0].text,"host prefix")
  testing.expect_value(t,labels[1].text,"first sentinel")
  testing.expect_value(t,labels[63].text,"tail sentinel")
  testing.expect(t,ui.add_decoration(&w,{5,6,7,8},.Ordinary,a.INK)==.None)
  _,e:=ui.commit_frame(&w)
  testing.expect(t,e==.None)
  actual:=ui.window_commands(&w)
  if testing.expect(t,len(actual)==len(reference)) {for cmd,i in actual {testing.expect_value(t,cmd,reference[i])}}
 }
 testing.expect(t,ui.begin_frame(&w,host)==.None)
 testing.expect(t,sample(&c,lesson,0))
 _,e:=ui.commit_frame(&w)
 testing.expect(t,e==.None && c.count>1)
 testing.expect_value(t,labels[0].text,"host prefix")
 testing.expect_value(t,labels[63].text,"tail sentinel")
}

@(test)
embedded_labels_borrow_caller_text_and_slot_clip :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for scale in ([2]f32{1,2}) {
  title := [5]u8{'T','i','t','l','e'}
  topic := [5]u8{'A','l','p','h','a'}
  formula := [3]u8{'x','+','1'}
  topics := [2]k.Topic{{id=string(topic[:]),formula=string(formula[:])},{id="beta"}}
  labels:[64]gp.Label
  labels[0].text="host prefix"
  c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=scale}
  testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
  testing.expect(t,ui.push_clip(&w,{100,80,400,200})==.None)
  testing.expect(t,relations(&c,{topics=topics[:]},string(title[:]),0,1500))
  testing.expect(t,ui.pop_clip(&w)==.None)
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  testing.expect_value(t,labels[0].text,"host prefix")
  testing.expect_value(t,labels[2].text,"Title")
  testing.expect_value(t,labels[3].text,"Alpha")
  testing.expect_value(t,labels[4].text,"x+1")
  for label in labels[1:c.count] {testing.expect_value(t,label.clip,c.bounds)}
  title[0]='M'
  topic[0]='O'
  formula[0]='y'
  testing.expect_value(t,labels[2].text,"Mitle")
  testing.expect_value(t,labels[3].text,"Olpha")
  testing.expect_value(t,labels[4].text,"y+1")
 }
}

@(test)
explain_survives_disposable_request_storage :: proc(t:^testing.T) {
 query := [6]u8{'m','a','t','r','i','x'}
 known_id := [11]u8{'c','o','o','r','d','i','n','a','t','e','s'}
 known := [1]string{string(known_id[:])}
 steps:[16]k.Step
 steps[2] = k.Step{topic=k.Topic{id="tail", formula="tail"}, start_ms=99}
 lesson, issue := explain(string(query[:]), known[:], steps[:])
 if !testing.expect(t, issue.code == .None && len(lesson.steps) == 2) {return}
 catalog := k.full_catalog()
 matrix_topic, basis: k.Topic
 for topic in catalog.topics {if topic.id=="matrix" {matrix_topic=topic}; if topic.id=="basis" {basis=topic}}
 testing.expect(t, &lesson.steps[0] == &steps[0] && raw_data(lesson.target) == raw_data(matrix_topic.id))
 for step,i in lesson.steps {
  original := basis if i==0 else matrix_topic
  testing.expect(t, raw_data(step.topic.id) == raw_data(original.id) && raw_data(step.topic.formula) == raw_data(original.formula) && raw_data(step.topic.narration) == raw_data(original.narration) && raw_data(step.topic.visual_id) == raw_data(original.visual_id) && raw_data(step.topic.aliases) == raw_data(original.aliases))
 }
 testing.expect(t, steps[2].topic.id == "tail" && steps[2].topic.formula == "tail" && steps[2].start_ms == 99)
 for &ch in query {ch = 'x'}
 for &ch in known_id {ch = 'x'}
 testing.expect_value(t, lesson.target, "matrix")
 testing.expect_value(t, lesson.steps[0].topic.id, "basis")
 testing.expect_value(t, lesson.steps[1].topic.id, "matrix")
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for i in ([2]int{1,0}) {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,lesson,lesson.steps[i].start_ms))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None && c.count>=3)
 }
}

@(test)
relation_large_disjoint_slot_keeps_host_frame_usable :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 topics:=[2]k.Topic{{id="a",formula="x"},{id="b",formula="y"}}
 labels:[64]gp.Label
 labels[0].text="host"
 labels[63].text="tail"
 slot:=ui.Rect{1000,1000,1.6e36,9e35}
 c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds=slot,scale=1}
 testing.expect(t,ui.viewport_valid(slot))
 testing.expect(t,ui.begin_frame(&w,{0,0,32,32})==.None)
 testing.expect(t,relations(&c,{topics=topics[:]},"Relations",1500,1500))
 testing.expect(t,!c.failed && c.count==10)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,labels[63].text,"tail")
 if testing.expect(t,c.count==10) {
  testing.expect_value(t,labels[2].text,"Relations")
  testing.expect_value(t,labels[3].text,"a")
  testing.expect_value(t,labels[5].text,"b")
  for label in labels[1:c.count] {
   testing.expect_value(t,label.clip,slot)
   testing.expect(t,label.baseline.x>=0 && label.baseline.x<=f64(slot.width))
   testing.expect(t,label.baseline.y>=0 && label.baseline.y<=f64(slot.height))
   testing.expect(t,label.size_pt>0 && label.size_pt<f64(slot.width))
  }
 }
 testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 commands:=ui.window_commands(&w)
 if testing.expect(t,len(commands)>0) {
  last:=commands[len(commands)-1]
  testing.expect_value(t,last.rect,ui.Rect{1,2,3,4})
  testing.expect_value(t,last.clip.b,ui.Bounds{0,0,32,32})
 }
}

@(test)
relation_clip_modes_and_edge_limit :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 topics:=[2]k.Topic{{id="a"},{id="b"}}
 edges:[12]k.Edge
 for &edge,i in edges {
  edge={from="a",to="b",kind=k.Relation(i%3)}
  if i%2==1 {edge.from="b"; edge.to="a"}
 }
 for scale in ([2]f32{1,2}) {
  for mode in 0..<3 {
   labels:[64]gp.Label
   c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=scale}
   testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
   if mode==1 {testing.expect(t,ui.push_clip(&w,{0,0,400,200})==.None)}
   if mode==2 {testing.expect(t,ui.push_clip(&w,{700,400,100,100})==.None)}
   testing.expect(t,relations(&c,{topics=topics[:],edges=edges[:]},"Relations",1500,1500))
   testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
   if mode!=0 {testing.expect(t,ui.pop_clip(&w)==.None)}
   _,err:=ui.commit_frame(&w)
   testing.expect(t,err==.None && c.count>2)
   commands:=ui.window_commands(&w)
   if mode==0 {
    // The straight Precedes links run in both directions between the nodes.
    // Their arrow wings must appear above the baseline near each destination.
    left_arrow,right_arrow:=false,false
    requires_arc,influences_arc:=false,false
    for cmd in commands {
     if cmd.rect.left>300 && cmd.rect.left<410 && cmd.rect.top>125 && cmd.rect.top<150 {
      if cmd.color.r==a.GOLD.r && cmd.color.g==a.GOLD.g && cmd.color.b==a.GOLD.b {requires_arc=true}
      if cmd.color.r==a.BLUE.r && cmd.color.g==a.BLUE.g && cmd.color.b==a.BLUE.b {influences_arc=true}
     }
     if cmd.color.r==a.MINT.r && cmd.color.g==a.MINT.g && cmd.color.b==a.MINT.b && cmd.rect.top<210 && cmd.rect.top>205 {
      if cmd.rect.left>=108 && cmd.rect.left<115 {left_arrow=true}
      if cmd.rect.left>=599 && cmd.rect.left<606 {right_arrow=true}
     }
    }
    testing.expect(t,left_arrow && right_arrow && requires_arc && influences_arc)
   }
   if testing.expect(t,len(commands)>1) {
    expected:=ui.Bounds{37,29,677,389}
    parent:=ui.Bounds{0,0,900,500}
    if mode==1 {expected={37,29,400,200}; parent={0,0,400,200}}
    for cmd in commands[:len(commands)-1] {
     if mode==2 {testing.expect(t,cmd.clip.empty)} else {testing.expect_value(t,cmd.clip.b,expected)}
    }
    if mode==2 {parent={700,400,800,500}}
    testing.expect_value(t,commands[len(commands)-1].clip.b,parent)
   }
  }
 }
}

@(test)
pythagoras_requests_and_prerequisite :: proc(t:^testing.T) {
 steps:[16]k.Step
 for query in ([5]string{"pythagoras", "Pythagorean theorem", "Explain Pythagorean theorem", "三平方の定理", "ピタゴラスの定理を説明して"}) {
  l,e:=explain(query,nil,steps[:])
  if !testing.expect(t,e.code==.None && len(l.steps)==2) {continue}
  testing.expect(t,l.steps[0].topic.id=="angle" && l.steps[1].topic.id=="pythagoras")
  testing.expect(t,l.steps[1].topic.visual_id=="pythagoras")
 }
 known:=[1]string{"angle"}
 l,e:=explain("pythagoras",known[:],steps[:])
 testing.expect(t,e.code==.None && len(l.steps)==1 && l.steps[0].topic.id=="pythagoras")
 _,bad:=explain("Explain Pythagorean theorem and integral",nil,steps[:])
 testing.expect(t,bad.code==.UnknownText)
}

@(test)
all_topics_direct_and_reordered_seeks :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for query in ([10]string{"angle","function","sine","limit","derivative","integral","coordinates","basis","matrix","pythagoras"}) {
  steps:[16]k.Step
  l,e:=explain(query,nil,steps[:])
  if !testing.expect(t,e.code==.None && len(l.steps)>0) {continue}
  for scale in ([2]f32{1,2}) {
   for reverse in ([2]bool{false,true}) {
    for n in 0..<len(l.steps) {
     i:=len(l.steps)-1-n if reverse else n
     for offset in ([2]i64{0,l.steps[i].topic.duration_ms/2}) {
      single:=[1]k.Step{l.steps[i]}
      single[0].start_ms=0
      direct:=k.Lesson{target=l.target,steps=single[:],total_ms=single[0].topic.duration_ms}
      commands:[]ui.Command
      saved:[]gp.Label
      for pass in 0..<2 {
       labels:[64]gp.Label
       c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=scale}
       testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
       subject:=direct
       seek:=offset
       if pass==1 {subject=l; seek=l.steps[i].start_ms+offset}
       testing.expect(t,sample(&c,subject,seek))
       _,err:=ui.commit_frame(&w)
       testing.expect(t,err==.None && c.count>=3 && len(ui.window_commands(&w))>0)
       // Landmarks are in authored coordinates; this slot maps them at half size.
       // Check the moving visual itself as well as its explanatory text.
       visual:=single[0].topic.visual_id
       half:=offset!=0
       px,py:f32
       color:=a.GOLD
       label_index:=-1
       expected:=""
       switch visual {
       case "angle":
        px,py=1090,366
        expected="θ = 0.00 radians"
        if half {px,py=782.72076,238.72078; expected="θ = 2.36 radians"}
        label_index=3
       case "limit":
        px,py=721,549.15
        expected="x = 0.100       x² = 0.010"
        if half {px,py=941.5,437.5875; expected="x = 1.150       x² = 1.322"}
        label_index=3
       case "sine":
        px,py=379,375
        if half {px=91}
        label_index=9
        expected="y = sin θ"
       case "derivative":
        px,py=558.88,546.6392
        expected="x = 0.18"
        if half {px,py=837.52,457.2422; expected="x = 1.47"}
        label_index=8
       case "integral":
        px,py=682,536.1875
        expected="2 rectangles"
        if half {px,py=539,547.8356; expected="17 rectangles"}
        color={0.23,0.48,0.87,0.65}
        label_index=8
       case "coordinates", "basis":
        px,py=680,500
        color=a.INK
        label_index=2
        expected=single[0].topic.formula
        if half {px,py=900,445; color=a.GOLD}
       case "shear":
        px,py=900,280
        if half {px=1010}
        color=a.BLUE
        label_index=2
        expected="2 e₁"
        if half {expected="2 Sₛe₁"}
       }
       if label_index>=0 {
        testing.expect_value(t,labels[label_index].text,expected)
        x,y:=37+px/2,29+py/2
        found:=false
        for cmd in ui.window_commands(&w) {
         if cmd.color==color && x>=cmd.rect.left-1 && x<=cmd.rect.left+cmd.rect.width+1 && y>=cmd.rect.top-1 && y<=cmd.rect.top+cmd.rect.height+1 {found=true}
        }
        testing.expect(t,found)
       }
       if single[0].topic.visual_id=="function" {
        expected_text:="x = 0.000       x² = 0.000" if offset==0 else "x = 1.000       x² = 1.000"
        testing.expect_value(t,labels[3].text,expected_text)
        x:f32=387 if offset==0 else 492
        y:f32=304 if offset==0 else 261.5
        marker:=false
        for cmd in ui.window_commands(&w) {
         if cmd.color==a.GOLD && cmd.rect.top==y && cmd.rect.left<x && cmd.rect.left+cmd.rect.width>x {marker=true}
        }
        testing.expect(t,marker)
       }
       if pass==0 {
        commands=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
        copy(commands,ui.window_commands(&w))
        saved=make([]gp.Label,c.count,context.temp_allocator)
        copy(saved,labels[:c.count])
       } else {
        actual:=ui.window_commands(&w)
        if testing.expect(t,len(actual)==len(commands)) {for cmd,j in actual {testing.expect_value(t,cmd,commands[j])}}
        if testing.expect(t,c.count==len(saved)) {for label,j in labels[:c.count] {testing.expect_value(t,label,saved[j])}}
       }
      }
     }
    }
   }
  }
 }
}

@(test)
relation_edge_limit_and_label_exhaustion :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 topics:=[2]k.Topic{{id="a"},{id="b"}}
 edges:[12]k.Edge
 for &edge,i in edges {
  edge={from="a",to="b",kind=k.Relation(i%3)}
  if i%2==1 {edge.from="b"; edge.to="a"}
 }
 for scale in ([2]f32{1,2}) {
  labels:[16]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=scale}
  testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
  testing.expect(t,relations(&c,{topics=topics[:],edges=edges[:]},"limit",1500,1500))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None && c.count>0)
  short:[1]gp.Label
  exhausted:=a.Canvas{window=&w,labels=short[:],bounds=c.bounds,scale=scale}
  testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
  testing.expect(t,ui.push_clip(&w,{0,0,400,200})==.None)
  testing.expect(t,!relations(&exhausted,{topics=topics[:],edges=edges[:]},"limit",1500,1500))
  testing.expect(t,exhausted.failed && exhausted.count==1)
  testing.expect(t,ui.pop_clip(&w)==.None)
  testing.expect(t,ui.pop_clip(&w)==.Clip_Underflow)
  ui.abort_frame(&w)
 }
}

@(test)
foundation_clip_allocation_failure :: proc(t:^testing.T) {
 track:mem.Tracking_Allocator
 mem.tracking_allocator_init(&track,context.allocator)
 defer mem.tracking_allocator_destroy(&track)
 probe:=Lesson_Fault{backing=mem.tracking_allocator(&track)}
 w:ui.Window
 ui.window_init(&w,mem.Allocator{procedure=lesson_fault_alloc,data=&probe})
 bounds:=ui.Rect{0,0,640,360}
 testing.expect(t,ui.begin_frame(&w,bounds)==.None)
 depth:=0
 for depth<128 {
  before:=probe.allocations
  testing.expect(t,ui.push_clip(&w,bounds)==.None)
  if probe.allocations>before {break}
  depth+=1
 }
 ui.abort_frame(&w)
 ui.window_close(&w)
 if !testing.expect(t,depth<128) {return}
 fault:=Lesson_Fault{backing=mem.tracking_allocator(&track)}
 ui.window_init(&w,mem.Allocator{procedure=lesson_fault_alloc,data=&fault})
 steps:[16]k.Step
 lesson,issue:=explain("coordinates",nil,steps[:])
 testing.expect(t,issue.code==.None)
 labels:[16]gp.Label
 labels[0].text="host"
 labels[1].text="tail"
 labels[15].text="far tail"
 c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds=bounds,scale=1}
 before_canvas:=c
 before_labels:=labels
 testing.expect(t,ui.begin_frame(&w,bounds)==.None)
 for _ in 0..<depth {testing.expect(t,ui.push_clip(&w,bounds)==.None)}
 fault.fail=true
 fault.attempts=1
 testing.expect(t,!sample(&c,lesson,0))
 testing.expect(t,fault.rejected>0 && !c.failed && c.count==1)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,c.window,before_canvas.window)
 testing.expect_value(t,c.bounds,before_canvas.bounds)
 testing.expect_value(t,c.scale,before_canvas.scale)
 testing.expect(t,raw_data(c.labels)==raw_data(before_canvas.labels) && len(c.labels)==len(before_canvas.labels))
 for label,i in labels {testing.expect_value(t,label,before_labels[i])}
 testing.expect(t,ui.pop_clip(&w)==.Allocation_Failed)
 ui.abort_frame(&w)
 ui.window_close(&w)
 testing.expect_value(t,len(track.allocation_map),0)
}

@(test)
relation_large_disjoint_slot_preserves_host :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 topics:=[2]k.Topic{{id="a"},{id="b"}}
 for scale in ([2]f32{1,2}) {
  labels:[16]gp.Label
  labels[0].text="host"
  c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={1000,1000,1.6e36,9e35},scale=scale}
  testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
  testing.expect(t,relations(&c,{topics=topics[:]},"large",1500,1500))
  testing.expect(t,!c.failed && c.count>1 && labels[0].text=="host" && labels[2].text=="large")
  testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
 }
}

@(test)
pythagoras_acute_labels_public_scene :: proc(t:^testing.T) {
 steps:[16]k.Step
 known:=[1]string{"angle"}
 l,e:=explain("pythagoras",known[:],steps[:])
 if !testing.expect(t,e.code==.None && len(l.steps)==1 && l.steps[0].topic.visual_id=="pythagoras") {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 // Before 5.5 seconds beta marks the lower-left acute angle. Afterwards
 // it marks the angle on the right of the upper central vertex.
 for ms in ([5]i64{1500,5499,5500,6000,7999}) {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,l,ms))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None && len(ui.window_commands(&w))>0)
  alpha,beta:gp.Label
  na,nb:=0,0
  for item in labels[:c.count] {
   if item.text=="α" {alpha=item; na+=1}
   if item.text=="β" {beta=item; nb+=1}
  }
  if !testing.expect(t,na==1 && nb==1) {continue}
  testing.expect(t,alpha.baseline.x>800 && alpha.baseline.x<880 && alpha.baseline.y>180 && alpha.baseline.y<250)
  if ms<5500 {
   testing.expect(t,beta.baseline.x>720 && beta.baseline.x<790 && beta.baseline.y>320 && beta.baseline.y<420)
  } else {
   testing.expect(t,beta.baseline.x>940 && beta.baseline.x<1020 && beta.baseline.y>180 && beta.baseline.y<250)
  }
  testing.expect(t,abs(alpha.baseline.x-beta.baseline.x)>40 || abs(alpha.baseline.y-beta.baseline.y)>40)
 }
}

@(test)
pythagoras_public_timeline :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 steps:[16]k.Step
 l,e:=explain("Explain Pythagorean theorem",nil,steps[:])
 if !testing.expect(t,e.code==.None && len(l.steps)==2 && l.total_ms==13000) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for ms in ([7]i64{-1,0,999,1000,7000,12999,13000}) {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect_value(t,sample(&c,l,ms),ms>=0 && ms<13000)
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
 }
 // The final public lesson frame must contain the theorem itself.
 {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,l,12999))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  found:=false
  for item in labels[:c.count] {if item.text=="a² + b² = c²" {found=true}}
  testing.expect(t,found)
 }
 step:=[1]k.Step{l.steps[1]}
 step[0].start_ms=0
 direct:=k.Lesson{target=l.target,steps=step[:],total_ms=step[0].topic.duration_ms}
 commands:[]ui.Command
 saved:[]gp.Label
 for pass in 0..<3 {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  subject:=l
  ms:i64=7000
  if pass==0 {subject=direct; ms=6000}
  testing.expect(t,sample(&c,subject,ms))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  actual:=ui.window_commands(&w)
  if pass==0 {
   commands=make([]ui.Command,len(actual),context.temp_allocator)
   copy(commands,actual)
   saved=make([]gp.Label,c.count,context.temp_allocator)
   copy(saved,labels[:c.count])
  } else {
   if testing.expect(t,len(actual)==len(commands)) {for command,i in actual {testing.expect_value(t,command,commands[i])}}
   if testing.expect(t,c.count==len(saved)) {for label,i in labels[:c.count] {testing.expect_value(t,label,saved[i])}}
  }
 }
}

@(test)
pythagoras_final_instant_is_sampleable :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 steps:[16]k.Step
 l,e:=explain("Explain Pythagorean theorem",nil,steps[:])
 if !testing.expect(t,e.code==.None && l.total_ms==13000) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 labels:[64]gp.Label
 c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
 testing.expect(t,sample(&c,l,l.total_ms-1))
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 triangles:=0
 for cmd in ui.window_commands(&w) {if cmd.shape==.Triangle {triangles+=1}}
 testing.expect_value(t,triangles,6)
 testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
 testing.expect(t,!sample(&c,l,l.total_ms))
 ui.abort_frame(&w)
}

@(test)
pythagoras_public_construction_transitions :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 steps:[16]k.Step
 l,e:=explain("Explain Pythagorean theorem",nil,steps[:])
 if !testing.expect(t,e.code==.None && len(l.steps)==2) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 times := [4]i64{2000,4000,9500,11500}
 expected := [4]string{"A right triangle", "Four matching triangles", "Subtract the triangles", "Expand and cancel"}
 for ms,i in times {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,l,ms))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  found:=false
  for item in labels[:c.count] {if item.text==expected[i] {found=true}}
  testing.expect(t,found)
 }
}

@(test)
pythagoras_angle_ray_and_arc :: proc(t:^testing.T) {
 steps:[16]k.Step
 l,e:=explain("Explain Pythagorean theorem",nil,steps[:])
 if !testing.expect(t,e.code==.None && len(l.steps)==2 && l.steps[0].topic.id=="angle" && l.steps[1].start_ms==1000) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for ms in ([2]i64{0,500}) {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,l,ms))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  ray,arc:=false,false
  x,y:f32=1000,366
  if ms==500 {x,y=846.36,302.36}
  for cmd in ui.window_commands(&w) {
   if cmd.color==a.GOLD && x>=cmd.rect.left-2 && x<=cmd.rect.left+cmd.rect.width+2 && y>=cmd.rect.top-2 && y<=cmd.rect.top+cmd.rect.height+2 {ray=true}
   if cmd.color==a.MINT && 1037.28>=cmd.rect.left-2 && 1037.28<=cmd.rect.left+cmd.rect.width+2 && 238.72>=cmd.rect.top-2 && 238.72<=cmd.rect.top+cmd.rect.height+2 {arc=true}
  }
  testing.expect(t,ray)
  if ms==500 {testing.expect(t,arc)}
 }
}

@(test)
pythagoras_embedded_clip_and_abort_frame :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 steps:[16]k.Step
 known:=[1]string{"angle"}
 lesson,issue:=explain("pythagoras",known[:],steps[:])
 if !testing.expect(t,issue.code==.None) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for scale in ([2]f32{1,2}) {
  labels:[64]gp.Label
  labels[0].text="host prefix"
  labels[63].text="tail sentinel"
  c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=scale}
  host:=ui.Rect{0,0,900,500}
  parent:=ui.Rect{100,80,300,200}
  testing.expect(t,ui.begin_frame(&w,host)==.None)
  testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
  testing.expect(t,ui.push_clip(&w,parent)==.None)
  clips:=w.buffers[1-w.committed].clips
  effective,_:=ui.raster_bounds(c.bounds,clips[len(clips)-1])
  testing.expect(t,sample(&c,lesson,7999))
  testing.expect(t,c.count>3 && labels[0].text=="host prefix" && labels[63].text=="tail sentinel")
  for item in labels[1:c.count] {testing.expect_value(t,item.clip,effective)}
  testing.expect(t,ui.pop_clip(&w)==.None)
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  previous:=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
  copy(previous,ui.window_commands(&w))
  // Leave room for almost all labels so the construction has already staged geometry.
  limit:=c.count-1
  labels[limit].text="capacity sentinel"
  c.labels=labels[:limit]
  c.count=1
  testing.expect(t,ui.begin_frame(&w,host)==.None)
  testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
  testing.expect(t,ui.push_clip(&w,parent)==.None)
  testing.expect(t,!sample(&c,lesson,7999) && c.failed && c.count==limit)
  testing.expect_value(t,labels[0].text,"host prefix")
  testing.expect_value(t,labels[limit].text,"capacity sentinel")
  testing.expect_value(t,labels[63].text,"tail sentinel")
  for item in labels[1:c.count] {testing.expect_value(t,item.clip,effective)}
  testing.expect(t,ui.pop_clip(&w)==.None)
  ui.abort_frame(&w)
  actual:=ui.window_commands(&w)
  if testing.expect(t,len(actual)==len(previous)) {for cmd,i in actual {testing.expect_value(t,cmd,previous[i])}}
 }
}

@(test)
taylor_explain_requests :: proc(t:^testing.T) {
 for query in ([6]string{"Taylor series","テイラー展開","マクローリン展開","sine polynomial","Explain Taylor series","テイラー展開を説明して"}) {
  out:[7]k.Step
  l,e:=explain(query,nil,out[:])
  if !testing.expect(t,e.code==.None && l.target=="taylor" && len(l.steps)==6) {continue}
  expected:=[6]string{"angle","function","sine","limit","derivative","taylor"}
  for step,i in l.steps {testing.expect(t,step.topic.id==expected[i])}
 }
}

@(test)
relation_taylor_arcs_render :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 catalog:=k.math_catalog()
 labels:[64]gp.Label
 c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,relations(&c,catalog,"Relations",1500,1500))
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 found_label:=false
 for label in labels[:c.count] {if label.text=="taylor" {found_label=true}}
 testing.expect(t,found_label)
 full:=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
 copy(full,ui.window_commands(&w))
 // Compare each isolated authored arc, including its two final arrowhead strokes,
 // with the full diagram. This also checks the two distinct destinations.
 for destination in ([2]string{"sine","derivative"}) {
  edge:=[1]k.Edge{{from="taylor",to=destination,kind=.Requires}}
  isolated_labels:[64]gp.Label
  isolated:=a.Canvas{window=&w,labels=isolated_labels[:],bounds=c.bounds,scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,relations(&isolated,{topics=catalog.topics,edges=edge[:]},"Relations",1500,1500))
  _,isolated_err:=ui.commit_frame(&w)
  testing.expect(t,isolated_err==.None)
  gold_count:=0
  for cmd in ui.window_commands(&w) {
   if cmd.color!=a.GOLD {continue}
   matched:=false
   for actual in full {if actual==cmd {matched=true; break}}
   testing.expect(t,matched)
   gold_count+=1
  }
  testing.expect(t,gold_count>=98)
 }
}

@(test)
taylor_public_seek_and_endpoint :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 steps:[16]k.Step
 l,e:=explain("Explain Taylor series",nil,steps[:])
 if !testing.expect(t,e.code==.None && len(l.steps)==6) {return}
 last:=l.steps[5]
 if !testing.expect(t,last.topic.id=="taylor" && last.topic.duration_ms==12000) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 times:=[11]i64{0,2999,3000,3001,5999,6000,6001,8999,9000,9001,11999}
 commands:[11][]ui.Command
 saved:[11][]gp.Label
 for ms,i in times {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
  testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
  testing.expect(t,sample(&c,l,last.start_ms+ms))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  commands[i]=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
  copy(commands[i],ui.window_commands(&w))
  saved[i]=make([]gp.Label,c.count,context.temp_allocator)
  copy(saved[i],labels[:c.count])
  stage := min(int(ms/3000), 3)
  degrees := [4]string{"Degree 1", "Degree 3", "Degree 5", "Degree 7"}
  errors := [4]string{"−0.502505", "+0.059995", "−0.003286", "+0.000104"}
  terms := [4]string{"x", "− x³ / 6", "+ x⁵ / 120", "− x⁷ / 5040"}
  found_degree, found_error := false, false
  found_terms: [4]bool
  for item in labels[:c.count] {
   if item.text == degrees[stage] {found_degree = true}
   if item.text == errors[stage] {found_error = true}
   for term, j in terms {if item.text == term {found_terms[j] = true}}
  }
  testing.expect(t, found_degree && found_error)
  for found, j in found_terms {testing.expect(t, found == (j <= stage))}
 }
 for i in ([5]int{10,4,0,8,4}) {
  labels:[64]gp.Label
  c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
  testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
  testing.expect(t,sample(&c,l,last.start_ms+times[i]))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  actual:=ui.window_commands(&w)
  if testing.expect(t,len(actual)==len(commands[i])) {for cmd,j in actual {testing.expect_value(t,cmd,commands[i][j])}}
  if testing.expect(t,c.count==len(saved[i])) {for label,j in labels[:c.count] {testing.expect_value(t,label,saved[i][j])}}
 }
 labels:[64]gp.Label
 c:=a.Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
 testing.expect(t,!sample(&c,l,l.total_ms))
 ui.abort_frame(&w)
}

@(test)
taylor_embedded_prerequisite_clip_and_retry :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 steps:[16]k.Step
 l,e:=explain("Explain Taylor series",nil,steps[:])
 if !testing.expect(t,e.code==.None && len(l.steps)==6) {return}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for scale in ([2]f32{1,2}) {
  for index in ([4]int{0,1,3,5}) {
   labels:[64]gp.Label
   labels[0].text="host prefix"
   c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=scale}
   host:=ui.Rect{0,0,900,500}
   parent:=ui.Rect{100,80,300,200}
   testing.expect(t,ui.begin_frame(&w,host)==.None)
   testing.expect(t,ui.push_clip(&w,parent)==.None)
   clips:=w.buffers[1-w.committed].clips
   effective,_:=ui.raster_bounds(c.bounds,clips[len(clips)-1])
   ms:=l.steps[index].start_ms+l.steps[index].topic.duration_ms/2
   testing.expect(t,sample(&c,l,ms))
   testing.expect(t,c.count>1 && labels[0].text=="host prefix")
   for item in labels[1:c.count] {testing.expect_value(t,item.clip,effective)}
   testing.expect(t,ui.add_decoration(&w,{1,2,3,4},.Ordinary,a.INK)==.None)
   testing.expect(t,ui.pop_clip(&w)==.None)
   _,err:=ui.commit_frame(&w)
   testing.expect(t,err==.None)
   previous:=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
   copy(previous,ui.window_commands(&w))
   c.labels=labels[:1]
   c.count=1
   testing.expect(t,ui.begin_frame(&w,host)==.None)
   testing.expect(t,!sample(&c,l,ms) && c.failed)
   ui.abort_frame(&w)
   actual:=ui.window_commands(&w)
   if testing.expect(t,len(actual)==len(previous)) {for cmd,i in actual {testing.expect_value(t,cmd,previous[i])}}
   c.labels=labels[:]
   c.count=1
   c.failed=false
   testing.expect(t,ui.begin_frame(&w,host)==.None)
   testing.expect(t,sample(&c,l,ms))
   _,retry_err:=ui.commit_frame(&w)
   testing.expect(t,retry_err==.None)
  }
 }
}
