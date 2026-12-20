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
