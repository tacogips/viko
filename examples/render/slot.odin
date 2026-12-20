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
