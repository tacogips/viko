#+build darwin
package lesson

import a "../animation"
import k "../knowledge"
import "core:math"
import ui "gekko:ui"

// A small directed diagram in authored order. Unlike cue_at this deliberately
// displays contextual links as well as mandatory prerequisites.
relations :: proc(c:^a.Canvas, catalog:k.Catalog, title:string, ms,duration:u64) -> bool {
	n:=len(catalog.topics)
	if !a.valid_canvas(c) || n<2 || n>7 || duration==0 || len(catalog.edges)>12 {return false}
	nodes:[7]a.Point
	for topic,i in catalog.topics {
		if topic.id=="" {return false}
		for other in catalog.topics[:i] {if other.id==topic.id {return false}}
		nodes[i]={125+1030*f64(i)/f64(n-1),365}
	}
	ends:[12][2]int
	for edge,i in catalog.edges {
		src,dst:=-1,-1
		for t,j in catalog.topics {
			if t.id==edge.from {src=j}
			if t.id==edge.to {dst=j}
		}
		if src<0 || dst<0 || src==dst || int(edge.kind)<0 || int(edge.kind)>2 {return false}
		ends[i]={src,dst}
	}
	if ui.push_clip(c.window,c.bounds) != .None {return false}
	t:=f64(min(ms,duration))/f64(duration)
	a.rect(c,0,0,1280,720,a.BG)
	a.label(c,68,54,17,"V I K O     /     C O N N E C T I O N S",a.MINT)
	a.label(c,66,114,40,title,a.INK)
	colors:=[k.Relation]a.Color{.Requires=a.GOLD,.Precedes=a.MINT,.Influences=a.BLUE}
	for e,i in catalog.edges {
		u:=clamp(t*f64(len(catalog.edges))-f64(i),0.0,1.0)
		if u==0 {continue}
		src,dst:=nodes[ends[i][0]],nodes[ends[i][1]]
		dir:=1.0 if src.x<dst.x else -1.0
		start,end:=src.x+dir*14,dst.x-dir*14
		h:=0.0 if e.kind==.Precedes else -min(160.0,abs(end-start)*0.32)
		color:=colors[e.kind]
		last:=a.Point{start,365}
		for j in 1..=96 {
			x:=u*f64(j)/96
			p:=a.Point{start+(end-start)*x,365+4*h*x*(1-x)}
			a.line(c,last,p,color,3)
			last=p
		}
		theta:=math.atan2(4*h*(1-2*u),end-start)
		for side in ([2]f64{-0.48,0.48}) {
			a.line(c,last,{last.x-14*math.cos(theta+side),last.y-14*math.sin(theta+side)},color,3)
		}
	}
	for topic,i in catalog.topics {
		a.dot(c,nodes[i],9,a.INK)
		a.label(c,nodes[i].x-55,412,21,topic.id,a.INK)
		formula_y:=444.0
		if n==7 && i%2==1 {formula_y=478}
		a.label(c,nodes[i].x-55,formula_y,17,topic.formula,a.DIM)
	}
	for name,i in ([3]string{"Requires","Precedes","Influences"}) {
		x:=68+f64(i)*250
		a.rect(c,x,597,26,4,colors[k.Relation(i)])
		a.label(c,x+39,605,19,name,a.DIM)
	}
	a.rect(c,68,681,1144,3,a.GRID)
	a.rect(c,68,681,1144*t,3,a.MINT)
	return ui.pop_clip(c.window) == .None && !c.failed
}
