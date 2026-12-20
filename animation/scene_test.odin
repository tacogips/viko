#+test
package animation

import "core:testing"
import ui "gekko:ui"
import gp "gekko:scene_paint"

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
			testing.expect(t,e==.None && c.count>=6)
			cmds:=ui.window_commands(&w)
			testing.expect(t,len(cmds)>300 && len(cmds)<32768)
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
 testing.expect(t,!sample(&c,.Shear,0,0))
 testing.expect(t,!sample(&c,.Shear,0,8000) && c.failed && c.count==1)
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
