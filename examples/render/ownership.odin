package main

import "core:mem"
import gp "gekko:scene_paint"
import ui "gekko:ui"
import a "../../animation"
import k "../../knowledge"
import lesson "../../lesson"

// Exercise the embedding contract through the same capture path used by the CLI.
ownership_capture_check :: proc() -> bool {
 track: mem.Tracking_Allocator
 mem.tracking_allocator_init(&track, context.allocator)
 defer mem.tracking_allocator_destroy(&track)
 alloc := mem.tracking_allocator(&track)
 for scale in ([2]f32{1,2}) {
  w:ui.Window
  ui.window_init(&w)
  p:gp.Painter
  if gp.init(&p,{max_quads=32768,max_labels=64},alloc)!=.None {ui.window_close(&w); return false}
  gen:u64
  retained:gp.Pixels
  snapshot:[]byte
  ok:=true
  for mode in 0..<3 {
   parent:=ui.Rect{0,0,900,500}
   if mode==1 {parent={85,29,25,360}}
   if mode==2 {parent={750,400,100,80}}
   title:=[12]u8{'B','o','r','r','o','w','e','d',' ','T','i','t'}
   topic:=[5]u8{'A','l','p','h','a'}
   formula:=[3]u8{'x','+','1'}
   topics:=[2]k.Topic{{id=string(topic[:]),formula=string(formula[:])},{id="beta"}}
   labels:[64]gp.Label
   labels[0]={text="host prefix",baseline={10,20},clip={0,0,900,500},size_pt=12,tint=a.INK}
   c:=a.Canvas{window=&w,labels=labels[:],count=1,bounds={37,29,640,360},scale=scale}
   if ui.begin_frame(&w,{0,0,900,500})!=.None || ui.push_clip(&w,parent)!=.None {ok=false; break}
   if !lesson.relations(&c,{topics=topics[:]},string(title[:]),0,1500) || ui.pop_clip(&w)!=.None {ui.abort_frame(&w);ok=false;break}
   _,e:=ui.commit_frame(&w)
   if e!=.None || labels[0].text!="host prefix" {ok=false;break}
   for i in 1..<c.count {
    cl,_:=ui.clip_from_viewport(parent)
    bounds,visible:=ui.raster_bounds(labels[i].clip,cl)
    if visible {labels[i].clip=bounds} else {labels[i].text=""}
   }
   gen+=1
   visible,err:=gp.capture(&p,{scene=&w,generation=gen,width=900,height=500,scale=f64(scale),clear=a.BG,labels=labels[:c.count]})
   if err!=.None {ok=false;break}
   if mode==0 {
    snapshot=make([]byte,len(visible.data))
    copy(snapshot,visible.data)
   }
   saved:=labels[2].text
   labels[2].text=""
   gen+=1
   reference,err2:=gp.capture(&p,{scene=&w,generation=gen,width=900,height=500,scale=f64(scale),clear=a.BG,labels=labels[:c.count]})
   if err2!=.None {gp.release(&visible);ok=false;break}
   if mode==0 && !pixels_equal(visible.data,snapshot) {ok=false}
   differences:=0
   left_of_boundary,right_of_boundary:=0,0
   for y in 0..<visible.height {for x in 0..<visible.width {
    offset:=y*visible.stride+x*4
    different:=false
    for j in 0..<4 {if visible.data[offset+j]!=reference.data[offset+j] {different=true}}
    if different {
     differences+=1
     if mode==0 {
      if x<int(110*scale) {left_of_boundary+=1} else {right_of_boundary+=1}
     }
     if mode==2 || (mode==1 && (x<int(85*scale) || x>=int(110*scale) || y<int(29*scale) || y>=int(389*scale))) {ok=false}
    }
   }}
   if mode<2 && differences==0 {ok=false}
   if mode==0 && (left_of_boundary==0 || right_of_boundary==0) {ok=false}
   if mode==0 {
    labels[2].text="Borrowed Tit"
    gen+=1
    literal,err3:=gp.capture(&p,{scene=&w,generation=gen,width=900,height=500,scale=f64(scale),clear=a.BG,labels=labels[:c.count]})
    if err3!=.None {ok=false} else {
     if !pixels_equal(visible.data,literal.data) || !pixels_equal(visible.data,snapshot) {ok=false}
     gp.release(&literal)
    }
    labels[2].text=saved
    retained=visible
   } else {
    if !pixels_equal(retained.data,snapshot) {ok=false}
    gp.release(&visible)
   }
   gp.release(&reference)
   if !ok {break}
  }
  gp.destroy(&p)
  if snapshot!=nil {
   if !pixels_equal(retained.data,snapshot) {ok=false}
   gp.release(&retained)
   delete(snapshot)
  }
  ui.window_close(&w)
  if !ok || len(track.allocation_map)!=0 || len(track.bad_free_array)!=0 {return false}
 }
 return true
}

pixels_equal :: proc(a,b:[]byte) -> bool {
 if len(a)!=len(b) {return false}
 for v,i in a {if v!=b[i] {return false}}
 return true
}
