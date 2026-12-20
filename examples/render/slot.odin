package main

import "core:os"
import gp "gekko:scene_paint"
import ui "gekko:ui"
import a "../../animation"
import k "../../knowledge"
import lesson "../../lesson"

// Capture the public lesson inside a host surface with a contrasting exterior.
pythagoras_slot_capture :: proc() -> bool {
 steps: [16]k.Step
 plan, issue := lesson.explain("Explain Pythagorean theorem", nil, steps[:])
 if issue.code != .None || plan.total_ms != 13000 {return false}
 w: ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 p: gp.Painter
 if gp.init(&p, {max_quads=32768, max_labels=64}) != .None {return false}
 defer gp.destroy(&p)
 for time, i in ([3]i64{0, 7000, 12999}) {
  labels: [64]gp.Label
  c := a.Canvas{window=&w, labels=labels[:], bounds={37,29,640,360}, scale=1}
  if ui.begin_frame(&w, {0,0,900,500}) != .None {return false}
  if !lesson.sample(&c, plan, time) {ui.abort_frame(&w); return false}
  _, e := ui.commit_frame(&w)
  if e != .None {return false}
  px, err := gp.capture(&p, {scene=&w, generation=u64(i+1), width=900, height=500, scale=1, clear={0.2,0.1,0.3,1}, labels=labels[:c.count]})
  if err != .None {return false}
  data := px.data
  for len(data)>0 {
   n, io_err := os.write(os.stdout, data)
   if io_err != nil || n<=0 {gp.release(&px); return false}
   data=data[n:]
  }
  gp.release(&px)
  free_all(context.temp_allocator)
 }
 return true
}

// Opt-in raw BGRA stream: scale 1 then 2; for each scale, parent full then
// left-clipped; for each parent, local milliseconds 0, 1000, 3000, 8250,
// 11999, 1000, 11999. Each seek emits title-present then title-suppressed.
// Frames are tightly ordered, with physical dimensions 900*scale by
// 500*scale and four bytes per pixel. The repeated final seek follows a
// backward seek. The host marker and label are included in every frame.
pythagoras_embedded_capture :: proc(taylor: bool) -> bool {
 steps: [16]k.Step
 request := "Explain Pythagorean theorem"
 visual := "pythagoras"
 title := "Pythagoras by area"
 if taylor {request = "Explain Taylor series"; visual = "taylor"; title = "Sine from odd powers"}
 plan, issue := lesson.explain(request, nil, steps[:])
 if issue.code != .None {return false}
 offset:i64 = -1
 for step in plan.steps {
  if step.topic.visual_id == visual {offset=step.start_ms; break}
 }
 if offset < 0 {return false}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 p:gp.Painter
 if gp.init(&p,{max_quads=32768,max_labels=64}) != .None {return false}
 defer gp.destroy(&p)
 generation:u64
 for scale in ([2]f32{1,2}) {
  for parent_index in 0..<2 {
   parent:=ui.Rect{0,0,900,500}
   if parent_index==1 {parent={100,0,800,500}}
   ages := []i64{0,1000,3000,8250,11999,1000,11999}
   if taylor {ages = []i64{0,1000,1500,3000,6000,8250,9000,11999,1000,11999}}
   for local in ages {
    labels:[64]gp.Label
    labels[0]={text="host prefix",baseline={710,35},clip={0,0,900,500},size_pt=12,tint=a.INK}
    c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=scale}
    if ui.begin_frame(&w,{0,0,900,500}) != .None {return false}
    // Caller geometry sits outside the slot, with empty space in its bounds.
    if ui.add_triangle(&w,{720,100},{820,100},{720,200},a.GOLD) != .None || ui.push_clip(&w,parent) != .None {ui.abort_frame(&w);return false}
    if !lesson.sample(&c,plan,offset+local) || ui.pop_clip(&w) != .None {ui.abort_frame(&w);return false}
    _,err:=ui.commit_frame(&w)
    if err != .None {return false}
    title_index: int = -1
    for i in 1..<c.count {if labels[i].text == title {title_index=i;break}}
    if title_index < 0 {return false}
    for suppressed in 0..<2 {
     if suppressed==1 {labels[title_index].text=""}
     generation+=1
     px,capture_err:=gp.capture(&p,{scene=&w,generation=generation,width=900,height=500,scale=f64(scale),clear={0.2,0.1,0.3,1},labels=labels[:c.count]})
     if capture_err != .None {return false}
     data:=px.data
     for len(data)>0 {
      n,io_err:=os.write(os.stdout,data)
      if io_err != nil || n<=0 {gp.release(&px);return false}
      data=data[n:]
     }
     gp.release(&px)
    }
    // Capture independent expected text and two deliberate corruptions for raster comparison.
    if taylor && parent_index == 0 && (local == 0 || local == 3000 || local == 6000 || local == 9000) {
     idx := 0
     if local == 3000 {idx = 1} else if local == 6000 {idx = 2} else if local == 9000 {idx = 3}
     expected := [4]string{"−0.502505", "+0.059995", "−0.003286", "+0.000104"}
     wrong_sign := [4]string{"+0.502505", "−0.059995", "+0.003286", "−0.000104"}
     wrong_digit := [4]string{"−0.502506", "+0.059996", "−0.003287", "+0.000105"}
     error_index := -1
     for i in 1..<c.count-1 {if labels[i].text == "sin(1.5) − P(1.5)" {error_index = i+1; break}}
     if error_index < 0 {return false}
     for reference in ([3]string{expected[idx], wrong_sign[idx], wrong_digit[idx]}) {
      labels[error_index].text = reference
      generation += 1
      px, capture_err := gp.capture(&p,{scene=&w,generation=generation,width=900,height=500,scale=f64(scale),clear={0.2,0.1,0.3,1},labels=labels[:c.count]})
      if capture_err != .None {return false}
      data := px.data
      for len(data)>0 {
       n, io_err := os.write(os.stdout,data)
       if io_err != nil || n<=0 {gp.release(&px);return false}
       data=data[n:]
      }
      gp.release(&px)
     }
    }
    free_all(context.temp_allocator)
   }
  }
 }
 return true
}

// Stream scale, concept, then full, clipped, host-only, and full without heading BGRA frames.
// Each frame is 900*scale by 500*scale pixels, four bytes per pixel.
taylor_foundations_capture :: proc() -> bool {
 steps:[16]k.Step
 plan,issue:=lesson.explain("Explain Taylor series",nil,steps[:])
 if issue.code!=.None {return false}
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 p:gp.Painter
 if gp.init(&p,{max_quads=32768,max_labels=64})!=.None {return false}
 defer gp.destroy(&p)
 generation:u64
 for scale in ([2]f32{1,2}) {
  for concept in ([4]string{"angle","function","limit","taylor"}) {
   time:i64 = -1
   for step in plan.steps {
    if step.topic.id==concept {time=step.start_ms+step.topic.duration_ms/2; break}
   }
   if time<0 {return false}
   for mode in 0..<4 {
    host_only:=mode==2
    parent:=ui.Rect{0,0,900,500}
    if mode==1 {parent={100,0,800,500}}
    labels:[64]gp.Label
    labels[0]={text="host prefix",baseline={710,35},clip={0,0,900,500},size_pt=12,tint=a.INK}
    c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=scale}
    if ui.begin_frame(&w,{0,0,900,500})!=.None {return false}
    if ui.add_triangle(&w,{720,100},{820,100},{720,200},a.GOLD)!=.None {ui.abort_frame(&w);return false}
    if !host_only {
     if ui.push_clip(&w,parent)!=.None {ui.abort_frame(&w);return false}
     clips:=w.buffers[1-w.committed].clips
     effective,_:=ui.raster_bounds(c.bounds,clips[len(clips)-1])
     if !lesson.sample(&c,plan,time) {ui.abort_frame(&w);return false}
     if labels[0].text!="host prefix" || labels[0].clip!=(ui.Rect{0,0,900,500}) {ui.abort_frame(&w);return false}
     for item in labels[1:c.count] {if item.clip!=effective {ui.abort_frame(&w);return false}}
     if ui.pop_clip(&w)!=.None {ui.abort_frame(&w);return false}
    }
    // This host drawing follows the lesson and must use the restored host clip.
    if ui.add_triangle(&w,{750,250},{850,250},{750,350},a.MINT)!=.None {ui.abort_frame(&w);return false}
    _,err:=ui.commit_frame(&w)
    if err!=.None {return false}
    commands:=ui.window_commands(&w)
    if len(commands)==0 || commands[len(commands)-1].clip.b!=(ui.Bounds{0,0,900,500}) {return false}
    if mode==3 {
     if c.count<3 {return false}
     labels[2].text=""
    }
    generation+=1
    px,capture_err:=gp.capture(&p,{scene=&w,generation=generation,width=900,height=500,scale=f64(scale),clear={0.2,0.1,0.3,1},labels=labels[:c.count]})
    if capture_err!=.None {return false}
    data:=px.data
    for len(data)>0 {
     n,io_err:=os.write(os.stdout,data)
     if io_err!=nil || n<=0 {gp.release(&px);return false}
     data=data[n:]
    }
    gp.release(&px)
    free_all(context.temp_allocator)
   }
  }
 }
 return true
}
