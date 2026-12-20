#+test
package animation

import "core:testing"
import "core:math"
import "core:mem"
import ui "gekko:ui"
import gp "gekko:scene_paint"

@(test)
pythagoras_geometry_invariants :: proc(t:^testing.T) {
 for legs in ([4][2]f64{{3,4},{4,3},{2,2},{1.5,2}}) {
  a,b:=legs.x,legs.y
  corners,cuts,ok:=pythagoras_geometry(a,b)
  testing.expect(t,ok)
  // Each cut must lie on its corresponding outer side, strictly between
  // corners; equal-length orthogonal edges alone do not establish placement.
  s:=a+b
  testing.expect(t,cuts[0].y==0 && cuts[0].x>0 && cuts[0].x<s)
  testing.expect(t,cuts[1].x==s && cuts[1].y>0 && cuts[1].y<s)
  testing.expect(t,cuts[2].y==s && cuts[2].x>0 && cuts[2].x<s)
  testing.expect(t,cuts[3].x==0 && cuts[3].y>0 && cuts[3].y<s)
  // Shoelace area independently checks that the leftover center and all
  // four corner triangles partition the enclosing square.
  twice_center:f64
  for i in 0..<4 {
   p,q:=cuts[i],cuts[(i+1)%4]
   twice_center+=p.x*q.y-p.y*q.x
  }
  testing.expect(t,math.abs(math.abs(twice_center)/2+4*(a*b/2)-(a+b)*(a+b))<1e-9)
  for i in 0..<4 {
   p,q,r:=cuts[i],cuts[(i+1)%4],cuts[(i+2)%4]
   dx,dy:=q.x-p.x,q.y-p.y
   ex,ey:=r.x-q.x,r.y-q.y
   testing.expect(t,math.abs(dx*dx+dy*dy-(a*a+b*b))<1e-9)
   testing.expect(t,math.abs(dx*ex+dy*ey)<1e-9)
   u,v:=cuts[i],cuts[(i+3)%4]
   x,y:=u.x-corners[i].x,u.y-corners[i].y
   z,w:=v.x-corners[i].x,v.y-corners[i].y
   testing.expect(t,math.abs(x*x+y*y-a*a)<1e-9)
   testing.expect(t,math.abs(z*z+w*w-b*b)<1e-9)
   testing.expect(t,math.abs(x*z+y*w)<1e-9)
   testing.expect(t,math.abs(math.abs(x*w-y*z)-a*b)<1e-9)
  }
 }
 for legs in ([4][2]f64{{0,1},{-1,1},{1,0},{1,-1}}) {
  _,_,ok:=pythagoras_geometry(legs.x,legs.y)
  testing.expect(t,!ok)
 }
}

Sampler_Fault_Allocator :: struct {backing: mem.Allocator, fail: bool, rejected: int, limit: int, attempts: int}
sampler_fault_alloc :: proc(data:rawptr, mode:mem.Allocator_Mode, size,alignment:int, old_memory:rawptr, old_size:int, loc := #caller_location) -> ([]byte,mem.Allocator_Error) {
 f:=(^Sampler_Fault_Allocator)(data)
 #partial switch mode {
 case .Alloc,.Alloc_Non_Zeroed,.Resize,.Resize_Non_Zeroed:
  if f.fail {
   f.attempts+=1
   if f.attempts > f.limit {f.rejected+=1; return nil,.Out_Of_Memory}
  }
 }
 return f.backing.procedure(f.backing.data,mode,size,alignment,old_memory,old_size,loc)
}

@(test)
sampler_clip_allocation_failure :: proc(t:^testing.T) {
 track:mem.Tracking_Allocator
 mem.tracking_allocator_init(&track,context.allocator)
 defer mem.tracking_allocator_destroy(&track)
 fault:=Sampler_Fault_Allocator{backing=mem.tracking_allocator(&track)}
 w:ui.Window
 ui.window_init(&w,mem.Allocator{procedure=sampler_fault_alloc,data=&fault})
 labels:[16]gp.Label
 labels[0].text="host"
 labels[1].text="sentinel"
 c:=Canvas{window=&w,labels=labels[:],count=1,bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 clips:=&w.buffers[1-w.committed].clips
 for len(clips^) < cap(clips^) {testing.expect(t,ui.push_clip(&w,c.bounds)==.None)}
 fault.fail=true
 testing.expect(t,!sample(&c,.Shear,0,8000))
 testing.expect(t,fault.rejected>0 && !c.failed && c.count==1)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,labels[1].text,"sentinel")
 testing.expect(t,ui.pop_clip(&w)==.Allocation_Failed)
 ui.abort_frame(&w)
 fault.fail=false
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,.Shear,0,8000))
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 ui.window_close(&w)
 testing.expect_value(t,len(track.allocation_map),0)
}

@(test)
sampler_partial_draw_failure_rolls_back :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 track:mem.Tracking_Allocator
 mem.tracking_allocator_init(&track,context.allocator)
 defer mem.tracking_allocator_destroy(&track)
 fault:=Sampler_Fault_Allocator{backing=mem.tracking_allocator(&track)}
 w:ui.Window
 ui.window_init(&w,mem.Allocator{procedure=sampler_fault_alloc,data=&fault})
 labels:[64]gp.Label
 labels[0].text="host"
 c:=Canvas{window=&w,labels=labels[:],count=1,bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,.Shear,0,8000))
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 previous:=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
 copy(previous,ui.window_commands(&w))
 expected_labels:=make([]gp.Label,c.count,context.temp_allocator)
 copy(expected_labels,labels[:c.count])
 labels[1]={}
 labels[3].text="tail sentinel"
 c.count=1
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,ui.push_clip(&w,c.bounds)==.None)
 testing.expect(t,ui.pop_clip(&w)==.None)
 fault.limit=1
 fault.fail=true
 testing.expect(t,!sample(&c,.Shear,0,8000))
 testing.expect(t,fault.rejected>0 && c.failed && c.count==3)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,labels[3].text,"tail sentinel")
 testing.expect_value(t,labels[1],expected_labels[1])
 testing.expect_value(t,labels[2],expected_labels[2])
 testing.expect(t,ui.pop_clip(&w)==.Allocation_Failed)
 ui.abort_frame(&w)
 actual:=ui.window_commands(&w)
 if testing.expect(t,len(actual)==len(previous)) {for cmd,i in actual {testing.expect_value(t,cmd,previous[i])}}
 fault.fail=false
 c.count=1
 c.failed=false
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,.Shear,0,8000))
 _,err=ui.commit_frame(&w)
 testing.expect(t,err==.None)
 actual=ui.window_commands(&w)
 if testing.expect(t,len(actual)==len(previous)) {for cmd,i in actual {testing.expect_value(t,cmd,previous[i])}}
 if testing.expect(t,c.count==len(expected_labels)) {for item,i in labels[:c.count] {testing.expect_value(t,item,expected_labels[i])}}
 ui.window_close(&w)
 testing.expect_value(t,len(track.allocation_map),0)
}

@(test)
transport_bounds :: proc(t:^testing.T) {
	m:=max(u64)
	testing.expect_value(t,elapsed(1,m,2),u64(0))
	testing.expect_value(t,elapsed(m,1,m),m-1)
	for now in 0..=10 {
		for n in 0..=12 {
			s:=Transport{u64(now),10,now<10}
			got:=advance(s,.Tick,u64(n))
			testing.expect_value(t,got.now,u64(min(now+n,10)))
			testing.expect_value(t,got.running,now+n<10)
			paused:=advance(s,.Pause)
			testing.expect_value(t,advance(paused,.Tick,u64(n)),paused)
			testing.expect_value(t,advance(paused,.Seek,u64(n)).now,u64(min(n,10)))
		}
	}
	testing.expect_value(t,advance({m-1,m,true},.Tick,m),Transport{m,m,false})
}

@(test)
embedded_frames :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	for v in Visual {
		for ms in ([4]u64{0,400,1000,400}) {
			labels:[64]gp.Label
			c:=Canvas{window=&w,labels=labels[:],bounds={32,42,640,360},scale=2}
			testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
			testing.expect(t,sample(&c,v,ms,1000))
			_,e:=ui.commit_frame(&w)
			testing.expect(t,e==.None)
			cmds:=ui.window_commands(&w)
			if v == .Pythagoras {
				// The construction starts with an empty diagram and reveals its
				// geometry over time; its explanatory labels are always present.
				testing.expect(t,c.count>=2 && len(cmds)<32768)
				if ms > 0 {testing.expect(t,len(cmds)>0)}
			} else {
				testing.expect(t,c.count>=6 && len(cmds)>300 && len(cmds)<32768)
			}
			for cmd in cmds {
				testing.expect_value(t,cmd.clip.b,ui.Bounds{32,42,672,402})
			}
			if v == .Shear {
				g:=shear_geometry(f64(ms)/1000)
				plane:=Plane{{-1,-1},{5,3},{570,170},{1230,610}}
				grid,_:=project(plane,{-1,2})
				shaft,_:=project(plane,{1,0})
				shoulder,_:=project(plane,(g.joint+g.tip)/2)
				for landmark in ([3]struct {p:Point, color:Color}{{grid,GRID},{shaft,MINT},{shoulder,GOLD}}) {
					q:=point(&c,landmark.p)
					found:=false
					for cmd in cmds {
						if cmd.color.r==landmark.color.r && cmd.color.g==landmark.color.g && cmd.color.b==landmark.color.b && q.x>=cmd.rect.left-1 && q.x<=cmd.rect.left+cmd.rect.width+1 && q.y>=cmd.rect.top-1 && q.y<=cmd.rect.top+cmd.rect.height+1 {found=true;break}
					}
					testing.expect(t,found)
				}
			}
		}
	}
}

@(test)
math_coordinate_contract :: proc(t:^testing.T) {
	p:=Plane{{-2,-4},{5,6},{100,60},{800,560}}
	for x in -2..=5 {
		for y in -4..=6 {
			v:=Point{f64(x),f64(y)}
			q,ok:=project(p,v)
			back,invertible:=unproject(p,q)
			testing.expect(t,ok && invertible && abs(back.x-v.x)<1e-12 && abs(back.y-v.y)<1e-12)
		}
	}
	_,bad:=project({}, {})
	testing.expect(t,!bad)
	for n in 2..=64 {
		sum:f64
		for i in 0..<n {
			_,h,dx,ok:=midpoint_square(i,n)
			testing.expect(t,ok)
			sum+=h*dx
		}
		testing.expect(t,abs(sum-(9.0-9.0/(4*f64(n*n))))<1e-12)
	}
}

@(test)
shear_seek_reproduces_commands :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 times := [7]u64{0,1000,2500,4000,5500,7000,8000}
 commands:[7][]ui.Command
 saved_labels:[7][]gp.Label
 for time,i in times {
  labels:[64]gp.Label
  c:=Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,.Shear,time,8000))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  commands[i]=make([]ui.Command,len(ui.window_commands(&w)),context.temp_allocator)
  copy(commands[i],ui.window_commands(&w))
  saved_labels[i]=make([]gp.Label,c.count,context.temp_allocator)
  copy(saved_labels[i],labels[:c.count])
 }
 transport:=Transport{0,8000,true}
 for pass in 0..<2 {
  for step in 0..<8 {
   order := [8]int{6, 2, 5, 0, 3, 1, 4, 2}
   i := step if pass == 0 else order[step]
   if pass == 0 && step == 7 {break}
   if pass == 0 {transport=advance(transport,.Tick,times[i]-transport.now)} else {transport=advance(transport,.Seek,times[i])}
   labels:[64]gp.Label
   c:=Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
   testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
   testing.expect(t,sample(&c,.Shear,transport.now,8000))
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
 }
 testing.expect_value(t,advance(Transport{0,8000,true},.Tick,max(u64)).now,u64(8000))
 for time in ([2]u64{8000,max(u64)}) {
  labels:[64]gp.Label
  c:=Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,.Shear,time,8000))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  actual:=ui.window_commands(&w)
  if testing.expect(t,len(actual)==len(commands[6])) {for cmd,j in actual {testing.expect_value(t,cmd,commands[6][j])}}
  if testing.expect(t,c.count==len(saved_labels[6])) {for label,j in labels[:c.count] {testing.expect_value(t,label,saved_labels[6][j])}}
 }
 labels:[1]gp.Label
 c:=Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,ui.push_clip(&w,{10,10,600,340})==.None)
 testing.expect(t,!sample(&c,.Shear,0,0))
 testing.expect(t,!sample(&c,.Shear,0,8000) && c.failed && c.count==1)
 testing.expect(t,ui.pop_clip(&w)==.None)
 testing.expect(t,ui.pop_clip(&w)==.Clip_Underflow)
 ui.abort_frame(&w)
}

@(test)
sampler_inactive_and_exact_fit :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 labels:[64]gp.Label
 labels[0].text="host"
 labels[1].text="sentinel"
 c:=Canvas{window=&w,labels=labels[:],count=1,bounds={0,0,640,360},scale=1}
 testing.expect(t,!sample(&c,.Shear,0,8000))
 testing.expect(t,!c.failed && c.count==1)
 testing.expect_value(t,labels[0].text,"host")
 testing.expect_value(t,labels[1].text,"sentinel")
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,.Shear,0,8000))
 count:=c.count
 expected:[64]gp.Label
 copy(expected[:],labels[:count])
 ui.abort_frame(&w)
 labels[1]={}
 c=Canvas{window=&w,labels=labels[:count],count=1,bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,sample(&c,.Shear,0,8000))
 testing.expect(t,!c.failed && c.count==count)
 for item,i in labels[:count] {testing.expect_value(t,item,expected[i])}
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None)
}

@(test)
shear_geometry_samples :: proc(t:^testing.T) {
 times := [7]f64{0, 0.125, 0.3125, 0.5, 0.6875, 0.875, 1}
 values := [7]f64{0, 0, 0.25, 0.5, 0.75, 1, 1}
 for time,i in times {
  g := shear_geometry(time)
  testing.expect(t,abs(g.s-values[i])<1e-9)
  testing.expect_value(t,g.first,Point{1,0})
  testing.expect_value(t,g.second,Point{values[i],1})
  testing.expect_value(t,g.joint,Point{2,0})
  testing.expect(t,abs(g.tip.x-(2+2*values[i]))<1e-9 && g.tip.y==2)
 }
}

@(test)
shear_explanation_tracks_transformation :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for ms in ([3]u64{0,4000,8000}) {
  labels:[64]gp.Label
  c:=Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,.Shear,ms,8000))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  expected := [3]string{"e₁", "e₂", "v"}
  if ms==4000 {expected=[3]string{"Sₛe₁", "Sₛe₂", "Sₛv"}}
  if ms==8000 {expected=[3]string{"Ae₁", "Ae₂", "Av"}}
  for text in expected {
   found:=false
   for item in labels[:c.count] {if item.text==text {found=true; break}}
   testing.expect(t,found)
  }
  if ms>0 {
   for text in ([4]string{"A: basis images", "Ae₁ = (1,0)", "Ae₂ = (1,1)", "s: 0 → 1     Sₛ(x,y) = (x + sy, y)"}) {
    found:=false
    for item in labels[:c.count] {if item.text==text {found=true; break}}
    testing.expect(t,found)
   }
  }
 }
}

@(test)
failed_canvas_does_not_emit_labels :: proc(t:^testing.T) {
	labels: [1]gp.Label
	c := Canvas{labels=labels[:]}
	plot(&c, nil, nil, 0, 1, 1, INK)
	label(&c, 68, 54, 17, "after", INK)
	testing.expect(t, c.failed)
	testing.expect_value(t, c.count, 0)
	testing.expect_value(t, labels[0].text, "")
}

// Check committed wing coverage independently of the drawing helper.
@(test)
shear_committed_wings :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for scale in ([2]f32{1,2}) {
  for ms in ([7]u64{0,1000,2500,4000,5500,7000,8000}) {
   labels:[64]gp.Label
   c:=Canvas{window=&w,labels=labels[:],bounds={37,29,640,360},scale=scale}
   testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
   testing.expect(t,sample(&c,.Shear,ms,8000))
   _,err:=ui.commit_frame(&w)
   testing.expect(t,err==.None)
   s:=clamp((f64(ms)/8000-0.125)*4.0/3.0,0.0,1.0)
   dx,dy:=220.0*(1+s),-220.0
   // The midpoint comes from the expected transformed vector, not the head.
   shaft_midpoint:=point(&c,Point{680+dx/2,500+dy/2})
   shaft_found:=false
   for cmd in ui.window_commands(&w) {
    blue:=cmd.color.r==BLUE.r && cmd.color.g==BLUE.g && cmd.color.b==BLUE.b
    covers:=shaft_midpoint.x>=cmd.rect.left-1 && shaft_midpoint.x<=cmd.rect.left+cmd.rect.width+1 && shaft_midpoint.y>=cmd.rect.top-1 && shaft_midpoint.y<=cmd.rect.top+cmd.rect.height+1
    if blue && covers {shaft_found=true}
   }
   testing.expect(t,shaft_found)
   length:=math.sqrt(dx*dx+dy*dy)
   ux,uy:=dx/length,dy/length
   for sign in ([2]f64{-1,1}) {
    q:=point(&c,Point{900+220*s+0.7*(-20*math.sqrt(2.0)*ux-sign*10*math.sqrt(2.0)*uy),280+0.7*(-20*math.sqrt(2.0)*uy+sign*10*math.sqrt(2.0)*ux)})
    found:=false
    for cmd in ui.window_commands(&w) {
     blue:=cmd.color.r==BLUE.r && cmd.color.g==BLUE.g && cmd.color.b==BLUE.b
     covers:=q.x>=cmd.rect.left-1 && q.x<=cmd.rect.left+cmd.rect.width+1 && q.y>=cmd.rect.top-1 && q.y<=cmd.rect.top+cmd.rect.height+1
     if blue && covers {found=true}
    }
    testing.expect(t,found)
   }
  }
 }
}

@(test)
failed_canvas_preserves_live_label_sentinels :: proc(t:^testing.T) {
 labels:[3]gp.Label
 labels[0].text="host prefix"
 labels[1].text="next sentinel"
 labels[2].text="tail sentinel"
 c:=Canvas{labels=labels[:],count=1}
 plot(&c,nil,nil,0,1,1,INK)
 label(&c,68,54,17,"after",INK)
 testing.expect(t,c.failed && c.count==1)
 testing.expect_value(t,labels[0].text,"host prefix")
 testing.expect_value(t,labels[1].text,"next sentinel")
 testing.expect_value(t,labels[2].text,"tail sentinel")
}

@(test)
sampler_rejects_invalid_visual_and_overflowing_viewport :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 labels:[2]gp.Label
 labels[0].text="host"
 labels[1].text="sentinel"
 c:=Canvas{window=&w,labels=labels[:],count=1,bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,{0,0,900,500})==.None)
 testing.expect(t,!sample(&c,Visual(99),0,1000))
 c.bounds={3e38,0,3e38,360}
 testing.expect(t,!sample(&c,.Sine,0,1000))
 testing.expect(t,!c.failed && c.count==1 && labels[0].text=="host" && labels[1].text=="sentinel")
 _,err:=ui.commit_frame(&w)
 testing.expect(t,err==.None && len(ui.window_commands(&w))==0)
}

@(test)
pythagoras_invalid_and_exhaustion :: proc(t:^testing.T) {
 for bad in ([3]f64{math.nan_f64(), math.inf_f64(1), math.inf_f64(-1)}) {
  _,_,left_ok:=pythagoras_geometry(bad,4)
  _,_,right_ok:=pythagoras_geometry(3,bad)
  testing.expect(t,!left_ok && !right_ok)
 }
 for legs in ([5][2]f64{{1e300,1},{1,1e300},{0,1},{-1,2},{1e308,1e308}}) {
  _,_,ok:=pythagoras_geometry(legs.x,legs.y)
  testing.expect(t,!ok)
 }
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 labels:[1]gp.Label
 c:=Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
 testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
 testing.expect(t,ui.push_clip(&w,c.bounds)==.None)
 testing.expect(t,!sample(&c,.Pythagoras,0,0))
 testing.expect(t,!sample(&c,.Pythagoras,0,12000) && c.failed)
 testing.expect(t,ui.pop_clip(&w)==.None)
 testing.expect(t,ui.pop_clip(&w)==.Clip_Underflow)
 ui.abort_frame(&w)
}

@(test)
pythagoras_overshoot_matches_endpoint :: proc(t:^testing.T) {
 defer free_all(context.temp_allocator)
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 expected:[]ui.Command
 for time,i in ([2]u64{12000,max(u64)}) {
  labels:[64]gp.Label
  c:=Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,.Pythagoras,time,12000))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  commands:=ui.window_commands(&w)
  if i==0 {expected=make([]ui.Command,len(commands),context.temp_allocator); copy(expected,commands)} else if testing.expect(t,len(commands)==len(expected)) {
   for command,j in commands {testing.expect_value(t,command,expected[j])}
  }
 }
}

@(test)
pythagoras_warmed_sampling_allocations :: proc(t:^testing.T) {
 fault:=Sampler_Fault_Allocator{backing=context.allocator}
 w:ui.Window
 ui.window_init(&w,mem.Allocator{procedure=sampler_fault_alloc,data=&fault})
 defer ui.window_close(&w)
 labels:[64]gp.Label
 // Warm both frame buffers at every sample time before counting allocations.
 for _ in 0..<2 {
  for i in 0..=120 {
   c:=Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
   testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
   testing.expect(t,sample(&c,.Pythagoras,u64(i*100),12000))
   _,err:=ui.commit_frame(&w)
   testing.expect(t,err==.None)
  }
 }
 fault.fail=true
 context_fault:=Sampler_Fault_Allocator{backing=context.allocator,fail=true}
 temp_fault:=Sampler_Fault_Allocator{backing=context.temp_allocator,fail=true}
 for i in 0..=120 {
  c:=Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  sampled:bool
  {
   context.allocator=mem.Allocator{procedure=sampler_fault_alloc,data=&context_fault}
   context.temp_allocator=mem.Allocator{procedure=sampler_fault_alloc,data=&temp_fault}
   sampled=sample(&c,.Pythagoras,u64(i*100),12000)
  }
  testing.expect(t,sampled)
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
 }
 testing.expect_value(t,context_fault.attempts,0)
 testing.expect_value(t,temp_fault.attempts,0)
 testing.expect_value(t,fault.attempts,0)
 fault.fail=false
}

// Completed center edges retain their projected positions across later phase changes.
@(test)
pythagoras_boundary_vertices :: proc(t:^testing.T) {
 w:ui.Window
 ui.window_init(&w)
 defer ui.window_close(&w)
 for ms in ([15]u64{1999,2000,2001,4999,5000,5001,7999,8000,8001,9999,10000,10001,10999,11000,11001}) {
  labels:[64]gp.Label
  c:=Canvas{window=&w,labels=labels[:],bounds={0,0,1280,720},scale=1}
  testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
  testing.expect(t,sample(&c,.Pythagoras,ms,12000))
  _,err:=ui.commit_frame(&w)
  testing.expect(t,err==.None)
  // Fixed points on both leg segments of each enclosing edge. These are
  // independent of the geometry helper and remain visible at every boundary.
  for vertex in ([8]Point{{810,180},{1020,180},{1140,270},{1140,480},{1050,600},{840,600},{720,510},{720,300}}) {
   q:=point(&c,vertex)
   found:=false
   for cmd in ui.window_commands(&w) {
    if cmd.color.r==INK.r && cmd.color.g==INK.g && cmd.color.b==INK.b && q.x>=cmd.rect.left-1 && q.x<=cmd.rect.left+cmd.rect.width+1 && q.y>=cmd.rect.top-1 && q.y<=cmd.rect.top+cmd.rect.height+1 {found=true}
   }
   testing.expect(t,found)
  }
  // The first triangle's cut is complete before the first boundary. The
  // remaining cuts are complete by the five-second boundary.
  cuts := [4]Point{{810,300},{1020,270},{1050,480},{840,510}}
  for vertex,i in cuts {
   if i>0 && ms<4999 {continue}
   q:=point(&c,vertex)
   found:=false
   for cmd in ui.window_commands(&w) {
    if cmd.color.r==GOLD.r && cmd.color.g==GOLD.g && cmd.color.b==GOLD.b && q.x>=cmd.rect.left-1 && q.x<=cmd.rect.left+cmd.rect.width+1 && q.y>=cmd.rect.top-1 && q.y<=cmd.rect.top+cmd.rect.height+1 {found=true}
   }
   testing.expect(t,found)
  }
  if ms<7999 {continue}
  for vertex in ([4]Point{{900,180},{1140,360},{960,600},{720,420}}) {
   q:=point(&c,vertex)
   found:=false
   for cmd in ui.window_commands(&w) {
    if cmd.color.r==MINT.r && cmd.color.g==MINT.g && cmd.color.b==MINT.b && q.x>=cmd.rect.left-3 && q.x<=cmd.rect.left+cmd.rect.width+3 && q.y>=cmd.rect.top-3 && q.y<=cmd.rect.top+cmd.rect.height+3 {found=true}
   }
   testing.expect(t,found)
  }
 }
}
