#+build darwin
package animation

import "core:math"
import "core:fmt"
import gp "gekko:scene_paint"
import ui "gekko:ui"

Visual :: enum {Sine, Derivative, Integral, Shear, Pythagoras, Taylor}

resolve :: proc(id:string) -> (Visual,bool) {
	switch id {
	case "sine": return .Sine,true
	case "derivative": return .Derivative,true
	case "integral": return .Integral,true
    case "shear": return .Shear,true
    case "pythagoras": return .Pythagoras,true
    case "taylor": return .Taylor,true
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
	return {f32(f64(c.bounds.left)+p.x*f64(c.bounds.width)/1280),f32(f64(c.bounds.top)+p.y*f64(c.bounds.height)/720)}
}

line :: proc(c:^Canvas,a,b:Point,color:Color,width:f64=2) {
	if c.failed {return}
	c.failed = ui.add_segment(c.window,point(c,a),point(c,b),f32(width*f64(c.bounds.width)/1280),c.scale,color) != .None
}

rect :: proc(c:^Canvas,x,y,w,h:f64,color:Color) {
	if c.failed || w<=0 || h<=0 {return}
	a := point(c,{x,y})
	c.failed = ui.add_decoration(c.window,{a.x,a.y,f32(w*f64(c.bounds.width)/1280),f32(h*f64(c.bounds.height)/720)},.Ordinary,color) != .None
}

// The host keeps borrowed text alive until draw or capture returns.
label :: proc(c:^Canvas,x,y,size:f64,s:string,color:Color) {
	if c.failed {return}
	if c.count < 0 || c.count >= len(c.labels) {c.failed=true; return}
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

valid_canvas :: proc(c:^Canvas) -> bool {
 return c != nil && c.window != nil && !c.failed && c.count >= 0 && c.count <= len(c.labels) && c.bounds.width > 0 && c.bounds.height > 0 && ui.viewport_valid(c.bounds) && c.scale > 0 && c.scale <= 16
}

// Append to a host-owned frame. No window creation, implicit clock or nested frame.
// Supply a 16:9 rectangle, enough label slots and a live temporary allocator.
sample :: proc(c:^Canvas,v:Visual,now,duration:u64) -> bool {
	if !valid_canvas(c) || duration == 0 || int(v) < 0 || int(v) > int(Visual.Taylor) {return false}
	t := f64(elapsed(now,0,duration))/f64(duration)
	entry_count := c.count
	if ui.push_clip(c.window,c.bounds) != .None {return false}
	clips := c.window.buffers[1-c.window.committed].clips
	label_clip,_ := ui.raster_bounds(c.bounds,clips[len(clips)-1])
	rect(c,0,0,1280,720,BG)
	label(c,68,54,17,"V I K O     /     M A T H E M A T I C S",MINT)
	titles := [Visual]string{.Sine="From a circle to a sine wave",.Derivative="The slope of a curve",.Integral="Accumulating area",.Shear="How a matrix moves a vector",.Pythagoras="Pythagoras by area",.Taylor="Sine from odd powers"}
	label(c,66,115,43,titles[v],INK)
	rect(c,68,681,1144,3,GRID)
	rect(c,68,681,1144*t,3,MINT)
	switch v {
	case .Sine: sine(c,t)
	case .Derivative,.Integral: calculus(c,v,t)
    case .Shear: shear(c,t)
    case .Pythagoras: pythagoras(c,t)
    case .Taylor: draw_taylor(c,now,duration)
	}
	clip_error := ui.pop_clip(c.window)
	for i in entry_count..<c.count {c.labels[i].clip = label_clip}
	return clip_error == .None && !c.failed
}

Shear_Geometry :: struct { s: f64, first, second, joint, tip: Point }

shear_geometry :: proc(t:f64) -> Shear_Geometry {
 s := clamp((t-0.125)*4.0/3.0,0.0,1.0)
 return {s, {1,0}, {s,1}, {2,0}, {2+2*s,2}}
}

// Two wings stay symmetric around the direction of travel.
arrow_head :: proc(c:^Canvas, from, tip:Point, color:Color, size:f64) {
 dx,dy := tip.x-from.x,tip.y-from.y
 length := math.sqrt(dx*dx+dy*dy)
 if length <= 0 {return}
 ux,uy := dx/length,dy/length
 line(c,tip,{tip.x-size*ux-size*0.5*uy,tip.y-size*uy+size*0.5*ux},color,3)
 line(c,tip,{tip.x-size*ux+size*0.5*uy,tip.y-size*uy-size*0.5*ux},color,3)
}

@(private)
shear :: proc(c:^Canvas,t:f64) {
 g := shear_geometry(t)
 plane := Plane{{-1,-1},{5,3},{570,170},{1230,610}}
 for x in -1..=5 {a,_:=project(plane,{f64(x),-1}); b,_:=project(plane,{f64(x),3}); line(c,a,b,GRID)}
 for y in -1..=3 {a,_:=project(plane,{-1,f64(y)}); b,_:=project(plane,{5,f64(y)}); line(c,a,b,GRID)}
 line(c,{570,500},{1230,500},DIM,2)
 line(c,{680,170},{680,610},DIM,2)
 for i in -1..=5 {line(c,{680+110*f64(i),495},{680+110*f64(i),505},DIM,2)}
 for i in -1..=3 {line(c,{675,500-110*f64(i)},{685,500-110*f64(i)},DIM,2)}
 for i in 0..<19 {
  x:=666+f64(i)*12
  line(c,{x,514},{x+6,514},DIM,2)
  y:=514-f64(i)*12
  line(c,{886,y},{886,y-6},DIM,2)
 }
 origin,_:=project(plane,{0,0})
 joint,_:=project(plane,g.joint)
 tip,_:=project(plane,g.tip)
 line(c,origin,joint,MINT,6)
 line(c,joint,tip,GOLD,6)
 label(c,760,490,20,"2 Sₛe₁" if t >= 0.125 && t < 0.875 else "2 Ae₁" if t >= 0.875 else "2 e₁",MINT)
 label(c,(joint.x+tip.x)/2+26,(joint.y+tip.y)/2+24,20,"2 Sₛe₂" if t >= 0.125 && t < 0.875 else "2 Ae₂" if t >= 0.875 else "2 e₂",GOLD)
 line(c,origin,tip,BLUE,3)
 dblue:=tip-origin
 blue_len:=math.sqrt(dblue.x*dblue.x+dblue.y*dblue.y)
 if blue_len>0 {
  u:=dblue/blue_len
  back:=20*math.sqrt(2.0)
  side:=10*math.sqrt(2.0)
  line(c,tip,tip-u*back+Point{-u.y,u.x}*side,BLUE,4)
  line(c,tip,tip-u*back-Point{-u.y,u.x}*side,BLUE,4)
 }
 // Fill a compact head with short strokes along the gold direction.
 d:=tip-joint
 length:=math.sqrt(d.x*d.x+d.y*d.y)
 if length>0 {
  u:=d/length
  for i in 0..<11 {
   depth:=f64(i)
   center:=tip-u*depth
   half:=depth*0.45
   line(c,center+Point{-u.y,u.x}*half,center-Point{-u.y,u.x}*half,GOLD,2)
  }
 }
 line(c,{900,500},{885,492},MINT,5)
 line(c,{900,500},{885,508},MINT,5)
 inset:=Point{180,570}
 first:=inset+Point{60*g.first.x,-60*g.first.y}
 second:=inset+Point{60*g.second.x,-60*g.second.y}
 line(c,inset,first,MINT,4)
 line(c,inset,second,GOLD,4)
 line(c,{240,570},{230,565},MINT,3)
 line(c,{240,570},{230,575},MINT,3)
 arrow_head(c,inset,second,GOLD,12)
 label(c,245,575,18,"Ae₁" if t >= 0.875 else "e₁" if t < 0.125 else "Sₛe₁",MINT)
 label(c,second.x+8,second.y-8,18,"Ae₂" if t >= 0.875 else "e₂" if t < 0.125 else "Sₛe₂",GOLD)
 label(c,340,565,20,"Original path",INK)
 for i in 0..<4 {line(c,{340+f64(i)*14,580},{348+f64(i)*14,580},DIM,2)}
 line(c,{396,580},{540,580},DIM,2)
 line(c,{540,580},{666,514},DIM,2)
 dot(c,{680,500},4,INK)
 label(c,68,280,26,"v = 2e₁ + 2e₂",INK)
 label(c,68,320,24,"2 Ae₁" if t >= 0.875 else "2 e₁" if t < 0.125 else "2 Sₛe₁",MINT)
 label(c,220,320,24,"+  2 Ae₂" if t >= 0.875 else "+  2 e₂" if t < 0.125 else "+  2 Sₛe₂",GOLD)
 label(c,68,360,24,"Av" if t >= 0.875 else "v" if t < 0.125 else "Sₛv",BLUE)
 if t >= 0.125 {
  label(c,68,165,22,"A: basis images",INK)
  label(c,68,205,24,"S₁ = A =",INK)
  // Matrix brackets enclose two stacked rows; colors identify the columns.
  line(c,{190,177},{182,177},INK,2)
  line(c,{182,177},{182,232},INK,2)
  line(c,{182,232},{190,232},INK,2)
  line(c,{260,177},{268,177},INK,2)
  line(c,{268,177},{268,232},INK,2)
  line(c,{268,232},{260,232},INK,2)
  label(c,198,199,22,"1",MINT)
  label(c,238,199,22,"1",GOLD)
  label(c,198,226,22,"0",MINT)
  label(c,238,226,22,"1",GOLD)
  label(c,295,195,21,"Ae₁ = (1,0)",MINT)
  label(c,295,228,21,"Ae₂ = (1,1)",GOLD)
  label(c,68,250,20,"s: 0 → 1     Sₛ(x,y) = (x + sy, y)",INK)
 }
 if t >= 0.875 {label(c,68,410,23,"Av = 2(1,0) + 2(1,1) = (4,2)",INK)}
}

// The four fixed cuts are quarter turns of one another; no triangle deforms.
triangle_fill :: proc(c:^Canvas, a,b,d:Point, color:Color) {
 if c.failed {return}
 c.failed = ui.add_triangle(c.window,point(c,a),point(c,b),point(c,d),color) != .None
}

pythagoras_geometry :: proc(a,b:f64) -> (corners,cuts:[4]Point, ok:bool) {
 if !(a>0 && b>0) || math.is_inf(a) || math.is_inf(b) || math.is_inf(a+b) {return {},{},false}
 s := a+b
 if s == a || s == b {return {},{},false}
 return [4]Point{{0,0},{s,0},{s,s},{0,s}}, [4]Point{{a,0},{s,a},{b,s},{0,b}}, true
}

// Smoothstep keeps each reveal continuous at both ends.
reveal :: proc(seconds, start, finish:f64) -> f64 {
 x := clamp((seconds-start)/(finish-start), 0.0, 1.0)
 return x*x*(3-2*x)
}

fade_color :: proc(color:Color, amount:f64) -> Color {
 result := color
 result.a *= f32(amount)
 return result
}

partial_line :: proc(c:^Canvas, a,b:Point, amount:f64, color:Color, width:f64) {
 if amount > 0 {line(c,a,{a.x+(b.x-a.x)*amount,a.y+(b.y-a.y)*amount},color,width)}
}

// The two unit vectors point from the vertex into the marked angle.
angle_corner :: proc(c:^Canvas, p,u,v:Point, size:f64, color:Color) {
 a := Point{p.x+u.x*size,p.y+u.y*size}
 b := Point{a.x+v.x*size,a.y+v.y*size}
 d := Point{p.x+v.x*size,p.y+v.y*size}
 line(c,a,b,color,2); line(c,b,d,color,2)
}

angle_arc :: proc(c:^Canvas, p:Point, radius, start, finish:f64, color:Color) {
 previous := Point{p.x+radius*math.cos(start),p.y+radius*math.sin(start)}
 for i in 1..=12 {
  a := start+(finish-start)*f64(i)/12
  next := Point{p.x+radius*math.cos(a),p.y+radius*math.sin(a)}
  line(c,previous,next,color,2)
  previous = next
 }
}

// Storyboard phase at normalized scene time; shared by rendering and replay.
pythagoras_phase :: proc(t:f64) -> int {
 sec := t*12
 if sec < 2 {return 0}
 if sec < 5 {return 1}
 if sec < 8 {return 2}
 if sec < 10 {return 3}
 if sec < 11 {return 4}
 return 5
}

pythagoras :: proc(c:^Canvas,t:f64) {
 corners,cuts,_ := pythagoras_geometry(3,4)
 for i in 0..<4 {corners[i] = {720+60*corners[i].x,180+60*corners[i].y}; cuts[i] = {720+60*cuts[i].x,180+60*cuts[i].y}}
 sec := t*12
 for i in 0..<4 {
  start := 0.7 if i == 0 else 2.0+f64(i-1)*0.65
  opacity := reveal(sec,start,start+0.6)
  if opacity > 0 {
   triangle_fill(c,corners[i],cuts[i],cuts[(i+3)%4],fade_color(GOLD,0.62*opacity))
  }
 }
 center := reveal(sec,8,8.5)
 if center > 0 {
  triangle_fill(c,cuts[0],cuts[1],cuts[2],fade_color(MINT,0.65*center))
  triangle_fill(c,cuts[0],cuts[2],cuts[3],fade_color(MINT,0.65*center))
 }
 for i in 0..<4 {
  partial_line(c,corners[i],corners[(i+1)%4],reveal(sec,f64(i)*0.22,f64(i)*0.22+0.65),INK,3)
  start := 0.7 if i == 0 else 2.0+f64(i-1)*0.65
  amount := reveal(sec,start,start+0.6)
  partial_line(c,cuts[(i+3)%4],cuts[i],amount,GOLD,3)
  if amount > 0 {
   u := Point{(cuts[i].x-corners[i].x)/180,(cuts[i].y-corners[i].y)/180}
   v := Point{(cuts[(i+3)%4].x-corners[i].x)/240,(cuts[(i+3)%4].y-corners[i].y)/240}
   angle_corner(c,corners[i],u,v,18,fade_color(INK,amount))
  }
 }
 for i in 0..<4 {partial_line(c,cuts[i],cuts[(i+1)%4],reveal(sec,5+f64(i)*0.28,5.5+f64(i)*0.28),MINT,4)}
 if sec >= 6.5 && sec < 8 {
  for i in 0..<4 {
   prev,next := cuts[(i+3)%4],cuts[(i+1)%4]
   u := Point{(prev.x-cuts[i].x)/300,(prev.y-cuts[i].y)/300}
   v := Point{(next.x-cuts[i].x)/300,(next.y-cuts[i].y)/300}
   angle_corner(c,cuts[i],u,v,22,fade_color(MINT,reveal(sec,6.5,7.2)))
  }
 }
 phase := pythagoras_phase(t)
 if phase == 0 {
  label(c,68,230,27,"A right triangle",INK)
  label(c,68,280,24,"Triangle area = ab / 2",GOLD)
  label(c,68,320,21,"Half of an a × b rectangle",DIM)
 } else if phase == 1 {
  label(c,68,230,27,"Four matching triangles",INK)
  label(c,68,280,24,"Each area = ab / 2",GOLD)
 } else if phase == 2 {
  label(c,68,230,27,"The center has equal sides",INK)
  label(c,68,280,24,"α + β = 90°",GOLD)
  label(c,68,325,24,"180° − (α + β) = 90°",MINT)
  label(c,68,370,22,"So the center is a square",INK)
 } else if phase == 3 {
  label(c,68,230,27,"Subtract the triangles",INK)
  label(c,68,285,26,"c² = (a+b)² − 4(ab/2)",MINT)
 } else if phase == 4 {
  label(c,68,230,27,"Expand and cancel",INK)
  label(c,68,285,25,"c² = a² + 2ab + b² − 2ab",INK)
  label(c,68,330,23,"+2ab and −2ab cancel",GOLD)
 } else {
  label(c,68,230,27,"The Pythagorean theorem",INK)
  label(c,68,290,34,"a² + b² = c²",MINT)
 }
 if sec < 5 {
  label(c,790,165,22,"a",GOLD); label(c,1020,165,22,"b",GOLD)
  label(c,690,310,22,"b",GOLD); label(c,850,310,22,"c",INK)
 }
 if sec >= 1.2 && sec < 5.5 {
  angle_arc(c,{900,180},48,2.2142974356,math.PI,INK)
  angle_arc(c,{720,420},48,-math.PI/2,-0.927295218,INK)
  label(c,826,222,20,"α",INK); label(c,740,350,20,"β",INK)
 }
 if sec >= 5.5 && sec < 8 {
  angle_arc(c,{900,180},48,2.2142974356,math.PI,INK)
  angle_arc(c,{900,180},48,0,0.643501109,INK)
  label(c,826,222,20,"α",INK); label(c,988,219,20,"β",INK)
 }
 if sec >= 8.5 {label(c,910,405,28,"c²",INK)}
}
