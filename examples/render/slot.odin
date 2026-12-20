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
pythagoras_embedded_capture :: proc() -> bool {
 steps: [16]k.Step
 plan, issue := lesson.explain("Explain Pythagorean theorem", nil, steps[:])
 if issue.code != .None {return false}
 offset:i64 = -1
 for step in plan.steps {
  if step.topic.visual_id == "pythagoras" {offset=step.start_ms; break}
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
   for local in ([7]i64{0,1000,3000,8250,11999,1000,11999}) {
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
    for i in 1..<c.count {if labels[i].text == "Pythagoras by area" {title_index=i;break}}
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
    free_all(context.temp_allocator)
   }
  }
 }
 return true
}
