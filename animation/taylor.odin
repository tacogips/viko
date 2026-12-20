package animation

import "core:math"

Taylor_Sample :: struct {
	sine, term, polynomial, error: f64,
}

// Quarter boundaries are rounded up without multiplying the duration.
// A zero duration has no stages and returns the initial degree.
taylor_stage :: proc(now, duration: u64) -> int {
	if duration == 0 {return 1}
	cursor := min(now, duration)
	degree := 1
	for n: u64 = 1; n <= 3; n += 1 {
		boundary := (duration / 4) * n + ((duration % 4) * n + 3) / 4
		if cursor >= boundary {degree += 2}
	}
	return degree
}

// Degrees are the odd truncations 1, 3, 5 and 7.
taylor_sample :: proc(x: f64, degree: int) -> Taylor_Sample {
	term, polynomial := x, x
	for d := 3; d <= min(degree, 7); d += 2 {
		term = -term * x * x / f64((d-1)*d)
		polynomial += term
	}
	sine := math.sin(x)
	return {sine, term, polynomial, sine-polynomial}
}

// Both curves share one fixed projection so their differences remain visible.
draw_taylor :: proc(c: ^Canvas, now, duration: u64) {
 plane := Plane{{-1.75,-1.8},{1.75,1.8},{80,170},{820,600}}
 degree := taylor_stage(now,duration)
 origin,_ := project(plane,{0,0})
 left,_ := project(plane,{-1.75,0})
 right,_ := project(plane,{1.75,0})
 top,_ := project(plane,{0,1.8})
 bottom,_ := project(plane,{0,-1.8})
 line(c,left,right,DIM,2)
 line(c,top,bottom,DIM,2)
 for x in ([5]f64{-math.PI/2,-1,0,1,math.PI/2}) {
  p,_ := project(plane,{x,0})
  line(c,{p.x,p.y-5},{p.x,p.y+5},DIM,2)
 }
 for y in ([3]f64{-1,0,1}) {
  p,_ := project(plane,{0,y})
  line(c,{p.x-5,p.y},{p.x+5,p.y},DIM,2)
 }
 label(c,origin.x-8,origin.y+25,17,"0",DIM)
 label(c,103,origin.y+25,17,"−π/2",DIM)
 label(c,232,origin.y+25,17,"−1",DIM)
 label(c,652,origin.y+25,17,"1",DIM)
 label(c,766,origin.y+25,17,"π/2",DIM)
 label(c,origin.x+10,267,17,"1",DIM)
 label(c,origin.x+10,510,17,"−1",DIM)
 label(c,810,origin.y-12,19,"x",INK)
 label(c,origin.x+12,185,19,"y",INK)
 last_sine,last_poly: Point
 for i in 0..=240 {
  x := -math.PI/2 + math.PI*f64(i)/240
  value := taylor_sample(x,degree)
  sine,_ := project(plane,{x,value.sine})
  poly,_ := project(plane,{x,value.polynomial})
  if i > 0 {
   line(c,last_sine,sine,BLUE,5)
   if (i-1)%8 < 5 {line(c,last_poly,poly,MINT,3)}
  }
  last_sine,last_poly = sine,poly
 }
 // Each stage starts its own sweep, independent of the previous frame.
 stage := u64((degree-1)/2)
 start := (duration/4)*stage + ((duration%4)*stage+3)/4
 next_stage := stage+1
 finish := duration
 if next_stage < 4 {
  finish = (duration/4)*next_stage + ((duration%4)*next_stage+3)/4
 }
 cursor := min(now,duration)
 progress: f64 = 1
 if finish > start {
  progress = min(1.0, f64(cursor-start)/f64(finish-start)/0.8)
 }
 probe_x := -math.PI/2 + (1.35+math.PI/2)*progress
 probe := taylor_sample(probe_x,degree)
 previous := probe.polynomial-probe.term
 probe_base,_ := project(plane,{probe_x,previous})
 probe_tip,_ := project(plane,{probe_x,probe.polynomial})
 probe_color := Color{1,0.36,0.52,1}
 line(c,probe_base,probe_tip,probe_color,4)
 dot(c,probe_base,4,probe_color)
 dot(c,probe_tip,6,probe_color)

 // The reference segment is drawn at its actual projected size.
 anchor := taylor_sample(1.5,degree)
 anchor_poly,_ := project(plane,{1.5,anchor.polynomial})
 anchor_sine,_ := project(plane,{1.5,anchor.sine})
 line(c,anchor_poly,anchor_sine,GOLD,3)
 dot(c,anchor_poly,3,GOLD)
 dot(c,anchor_sine,3,GOLD)

 // Static text lives through host capture, including when temporary allocation is disabled.
 label(c,880,190,22,"Taylor approximation",INK)
 line(c,{880,220},{930,220},BLUE,5)
 label(c,944,227,19,"sin(x)",INK)
 for i in 0..<4 {line(c,{880+f64(i)*13,252},{887+f64(i)*13,252},MINT,3)}
 label(c,944,259,19,"polynomial",INK)
 line(c,{880,284},{930,284},probe_color,4)
 label(c,944,291,19,"new term",INK)
 line(c,{880,316},{930,316},GOLD,4)
 label(c,944,323,19,"error at x = 1.5",INK)
 index := (degree-1)/2
 degrees := [4]string{"Degree 1", "Degree 3", "Degree 5", "Degree 7"}
 label(c,880,370,24,degrees[index],MINT)
 label(c,880,405,20,"P(x) =",INK)
 terms := [4]string{"x", "− x³ / 6", "+ x⁵ / 120", "− x⁷ / 5040"}
 for i in 0..=index {
  label(c,905,438+f64(i)*32,22,terms[i],GOLD if i == index else INK)
 }
 errors := [4]string{"−0.502505", "+0.059995", "−0.003286", "+0.000104"}
 label(c,880,582,19,"sin(1.5) − P(1.5)",INK)
 label(c,880,608,22,errors[index],GOLD)

 // Fixed symmetric square-root scale, shared by all four stages.
 bar_center: f64 = 1040
 bar_width := 120 * math.sqrt(math.abs(anchor.error)/0.503)
 bar_end := bar_center + bar_width
 if anchor.error < 0 {bar_end = bar_center-bar_width}
 line(c,{920,630},{1160,630},DIM,2)
 line(c,{bar_center,620},{bar_center,640},INK,2)
 line(c,{bar_center,630},{bar_end,630},GOLD,7)
 label(c,920,660,16,"−√error       0       +√error",DIM)

}
