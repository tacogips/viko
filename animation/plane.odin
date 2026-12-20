package animation

import "core:math"

// An invertible Cartesian window. Domain corners use y-up coordinates.
// View corners are top left and bottom right in the scene's design space.
Plane :: struct {
	low,high,top_left,bottom_right: Point,
}

@(private)
valid :: proc(p:Plane) -> bool {
	for v in ([2]Point{p.high-p.low,p.bottom_right-p.top_left}) {
		if !(v.x>0 && v.y>0) || math.is_inf(v.x) || math.is_inf(v.y) {return false}
	}
	return true
}

project :: proc(p:Plane,x:Point) -> (Point,bool) {
	if !valid(p) {return {},false}
	u:=(x-p.low)/(p.high-p.low)
	q:=p.top_left+Point{u.x,1-u.y}*(p.bottom_right-p.top_left)
	return q,!math.is_nan(q.x) && !math.is_nan(q.y) && !math.is_inf(q.x) && !math.is_inf(q.y)
}

unproject :: proc(p:Plane,pixel:Point) -> (Point,bool) {
	return project({p.top_left,p.bottom_right,p.low,p.high},pixel)
}

// Midpoint sample of x² on [0,3]. The drawing and area label use the same
// sample. The exact error identity is proved in proofs/Calculus.lean.
midpoint_square :: proc(i,n:int) -> (x,height,dx:f64,ok:bool) {
	if i<0 || i>=n || n>16384 {return}
	dx=3/f64(n)
	x=(f64(i)+0.5)*dx
	return x,x*x,dx,true
}
