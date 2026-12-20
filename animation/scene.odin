#+build darwin
package animation

import "core:math"
import "core:fmt"
import gp "gekko:scene_paint"
import ui "gekko:ui"

Visual :: enum {Sine, Derivative, Integral}

resolve :: proc(id:string) -> (Visual,bool) {
	switch id {
	case "sine": return .Sine,true
	case "derivative": return .Derivative,true
	case "integral": return .Integral,true
	}
	return {},false
}

Canvas :: struct {
	window: ^ui.Window,
	labels: []gp.Label,
	count: int,
	bounds: ui.Rect,
	scale: f32,
	failed: bool,
}

Point :: [2]f64
Color :: ui.Color
INK :: Color{0.93,0.96,1,1}
DIM :: Color{0.61,0.69,0.79,1}
MINT :: Color{0.32,0.91,0.77,1}
GOLD :: Color{1,0.73,0.36,1}
BLUE :: Color{0.49,0.64,1,1}
GRID :: Color{0.13,0.18,0.26,1}
BG :: Color{0.039,0.059,0.10,1}

@(private)
point :: proc(c:^Canvas,p:Point) -> ui.Point {
	return {c.bounds.left+f32(p.x)*c.bounds.width/1280,c.bounds.top+f32(p.y)*c.bounds.height/720}
}

line :: proc(c:^Canvas,a,b:Point,color:Color,width:f64=2) {
	if c.failed {return}
	c.failed = ui.add_segment(c.window,point(c,a),point(c,b),f32(width)*c.bounds.width/1280,c.scale,color) != .None
}

rect :: proc(c:^Canvas,x,y,w,h:f64,color:Color) {
	if c.failed || w<=0 || h<=0 {return}
	a := point(c,{x,y})
	c.failed = ui.add_decoration(c.window,{a.x,a.y,f32(w)*c.bounds.width/1280,f32(h)*c.bounds.height/720},.Ordinary,color) != .None
}

// The host keeps borrowed text alive until draw or capture returns.
label :: proc(c:^Canvas,x,y,size:f64,s:string,color:Color) {
	if c.count >= len(c.labels) {c.failed=true; return}
	a := point(c,{x,y})
	c.labels[c.count]={text=s,baseline={f64(a.x),f64(a.y)},clip=c.bounds,size_pt=size*f64(c.bounds.width)/1280,tint=color}
	c.count += 1
}

dot :: proc(c:^Canvas,p:Point,r:f64,color:Color) {
	for i in 0..<int(2*r) {
		d := f64(i)+0.5-r
		w := math.sqrt(max(0.0,r*r-d*d))
		rect(c,p.x-w,p.y-r+f64(i),w*2,1,color)
	}
}

// User-defined parametric curves. A false sample breaks the path at a discontinuity.
Curve :: #type proc(t:f64, data:rawptr) -> (Point,bool)
plot :: proc(c:^Canvas,curve:Curve,data:rawptr,start,end:f64,segments:int,color:Color,width:f64=3) {
	if curve == nil || segments < 1 || segments > 16384 {c.failed=true;return}
	last:Point
	connected := false
	for j in 0..=segments {
		p,ok := curve(start+(end-start)*f64(j)/f64(segments),data)
		if ok && connected {line(c,last,p,color,width)}
		last,connected = p,ok
		if c.failed {return}
	}
}

@(private)
circle :: proc(t:f64,_:rawptr) -> (Point,bool) {
	return {235+144*math.cos(t),375-144*math.sin(t)},true
}
@(private)
wave :: proc(t:f64,_:rawptr) -> (Point,bool) {
	return {480+704*t/(2*math.PI),375-144*math.sin(t)},true
}
@(private)
parabola :: proc(x:f64,_:rawptr) -> (Point,bool) {
	return project({{0,0},{3,9},{520,170},{1168,548}},{x,x*x})
}

@(private)
sine :: proc(c:^Canvas,t:f64) {
	a := t*2*math.PI
	for i in 0..=8 {rect(c,480+88*f64(i),195,1,360,GRID)}
	for i in -2..=2 {rect(c,480,375+72*f64(i),704,1,GRID)}
	rect(c,63,375,339,1.5,DIM)
	rect(c,235,202,1.5,346,DIM)
	rect(c,480,375,712,1.5,DIM)
	rect(c,480,195,1.5,360,DIM)
	plot(c,circle,nil,0,2*math.PI,160,BLUE)
	plot(c,wave,nil,0,a,180,MINT,4)
	p,_ := circle(a,nil)
	q,_ := wave(a,nil)
	line(c,{235,375},p,INK,3)
	line(c,{p.x,375},p,GOLD,4)
	for x:=p.x; x<q.x; x+=12 {rect(c,x,p.y-0.75,min(6.0,q.x-x),1.5,{1,0.73,0.36,0.68})}
	dot(c,p,7,GOLD)
	dot(c,q,8,MINT)
	for s,i in ([5]string{"0","π/2","π","3π/2","2π"}) {label(c,475+176*f64(i),583,19,s,DIM)}
	label(c,445,237,18,"1",DIM)
	label(c,432,525,18,"−1",DIM)
	label(c,68,642,30,"y = sin θ",MINT)
	label(c,480,642,21,fmt.tprintf("θ = %.2fπ       sin θ = %.3f",2*t,math.sin(a)),INK)
}

@(private)
calculus :: proc(c:^Canvas,v:Visual,t:f64) {
	for i in 0..=6 {rect(c,520+108*f64(i),158,1,392,GRID)}
	for i in 0..=9 {rect(c,488,548-42*f64(i),706,1,GRID)}
	rect(c,488,548,715,2,DIM)
	rect(c,520,148,2,413,DIM)
	for i in 0..=3 {label(c,514+216*f64(i),582,19,fmt.tprintf("%d",i),DIM)}
	label(c,68,238,39,"f(x) = x²",INK)
	if v == .Derivative {
		x := 0.18+2.58*t
		p,_ := parabola(x,nil)
		rect(c,p.x,p.y,2,548-p.y,GOLD)
		line(c,{p.x-112,p.y+112*84*x/216},{p.x+112,p.y-112*84*x/216},GOLD,4)
		label(c,68,318,31,"f′(x) = 2x",GOLD)
		label(c,68,406,23,fmt.tprintf("x = %.2f",x),DIM)
		label(c,68,448,23,fmt.tprintf("Slope = %.2f",2*x),INK)
	} else {
		n := 2+int(62*t*t)
		sum:f64
		for i in 0..<n {
			_,h,dx,_ := midpoint_square(i,n)
			sum += h*dx
			rect(c,521+216*dx*f64(i),548-42*h,216*dx-2,42*h,{0.23,0.48,0.87,0.65})
		}
		label(c,68,318,31,"∫₀³ x² dx = 9",BLUE)
		label(c,68,406,23,fmt.tprintf("%d rectangles",n),DIM)
		label(c,68,448,23,fmt.tprintf("Area ≈ %.4f",sum),INK)
	}
	plot(c,parabola,nil,0,3,180,MINT,4)
	if v == .Derivative {p,_ := parabola(0.18+2.58*t,nil);dot(c,p,8,GOLD)}
	label(c,68,642,22,"The tangent follows the instantaneous rate of change." if v == .Derivative else "Midpoint sums approach the area under the curve.",DIM)
}

// Append to a host-owned frame. No window creation, implicit clock or nested frame.
// Supply a 16:9 rectangle, enough label slots and a live temporary allocator.
sample :: proc(c:^Canvas,v:Visual,now,duration:u64) -> bool {
	if c == nil || c.window == nil || duration == 0 || c.bounds.width <= 0 || c.bounds.height <= 0 || !(c.scale>0 && c.scale<=16) {return false}
	t := f64(elapsed(now,0,duration))/f64(duration)
	if ui.push_clip(c.window,c.bounds) != .None {return false}
	rect(c,0,0,1280,720,BG)
	label(c,68,54,17,"V I K O     /     M A T H E M A T I C S",MINT)
	titles := [Visual]string{.Sine="From a circle to a sine wave",.Derivative="The slope of a curve",.Integral="Accumulating area"}
	label(c,66,115,43,titles[v],INK)
	rect(c,68,681,1144,3,GRID)
	rect(c,68,681,1144*t,3,MINT)
	switch v {
	case .Sine: sine(c,t)
	case .Derivative,.Integral: calculus(c,v,t)
	}
	return ui.pop_clip(c.window) == .None && !c.failed
}
