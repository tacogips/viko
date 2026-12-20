#+build darwin
package lesson

import a "../animation"
import k "../knowledge"
import ui "gekko:ui"
import "core:math"
import "core:fmt"
import "core:strings"

// Accept an exact catalog key or a single-topic request in a small,
// deterministic grammar. Ambiguous or unsupported prompts fail closed.
explain :: proc(text:string, known:[]string, output:[]k.Step) -> (k.Lesson,k.Issue) {
	query := strings.trim_space(text)
	for prefix in ([4]string{"Explain ","explain ","Visualize ","visualize "}) {
		if strings.has_prefix(query,prefix) {query=query[len(prefix):];break}
	}
	for suffix in ([4]string{"を説明して","を可視化して","をアニメーションにして","について教えて"}) {
		if strings.has_suffix(query,suffix) {query=query[:len(query)-len(suffix)];break}
	}
	return k.compile(k.full_catalog(),query,known,output)
}

// The caller retains both the lesson storage and the canvas label buffer.
sample :: proc(c:^a.Canvas, lesson:k.Lesson, ms:i64) -> bool {
	step,local,ok:=k.cue_at(lesson,ms)
	if !ok || !a.valid_canvas(c) {return false}
	topic:=step.topic
	if v,found:=a.resolve(topic.visual_id);found {
		return a.sample(c,v,u64(local),u64(topic.duration_ms))
	}
	if topic.visual_id != "coordinates" && topic.visual_id != "basis" && topic.visual_id != "angle" && topic.visual_id != "function" && topic.visual_id != "limit" {return false}
	entry_count := c.count
	if ui.push_clip(c.window,c.bounds) != .None {return false}
	clips := c.window.buffers[1-c.window.committed].clips
	label_clip,_ := ui.raster_bounds(c.bounds,clips[len(clips)-1])
	t:=f64(local)/f64(topic.duration_ms)
	a.rect(c,0,0,1280,720,a.BG)
	a.label(c,68,54,17,"V I K O     /     F O U N D A T I O N S",a.MINT)
	a.label(c,68,115,38,topic.narration,a.INK)
	a.label(c,68,350,48,topic.formula,a.MINT)
	switch topic.visual_id {
	case "coordinates", "basis":
        plane := a.Plane{{-1,-1},{5,3},{570,170},{1230,610}}
        for x in -1..=5 {p,_:=a.project(plane,{f64(x),-1}); q,_:=a.project(plane,{f64(x),3}); a.line(c,p,q,a.GRID)}
        for y in -1..=3 {p,_:=a.project(plane,{-1,f64(y)}); q,_:=a.project(plane,{5,f64(y)}); a.line(c,p,q,a.GRID)}
        origin,_ := a.project(plane,{0,0})
        xaxis0,_ := a.project(plane,{-1,0}); xaxis1,_ := a.project(plane,{5,0})
        yaxis0,_ := a.project(plane,{0,-1}); yaxis1,_ := a.project(plane,{0,3})
        a.line(c,xaxis0,xaxis1,a.DIM,2)
        a.line(c,yaxis0,yaxis1,a.DIM,2)
        for i in -1..=5 {p,_:=a.project(plane,{f64(i),0}); a.line(c,p+ a.Point{0,-5},p+a.Point{0,5},a.DIM,2)}
        for i in -1..=3 {p,_:=a.project(plane,{0,f64(i)}); a.line(c,p+a.Point{-5,0},p+a.Point{5,0},a.DIM,2)}
        a.dot(c,origin,4,a.INK)
        progress := clamp(t*3,0.0,1.0)
        rise := clamp((t-1.0/3.0)*3,0.0,1.0)
        moving,_ := a.project(plane,{2*progress,0})
        bend,_ := a.project(plane,{2,0})
        rising,_ := a.project(plane,{2,2*rise})
        a.line(c,origin,moving,a.MINT,4)
        a.line(c,bend,rising,a.GOLD,4)
        if topic.visual_id == "basis" {
            a.line(c,{180,570},{240,570},a.MINT,4)
            a.line(c,{180,570},{180,510},a.GOLD,4)
            a.arrow_head(c,{180,570},{240,570},a.MINT,10)
            a.arrow_head(c,{180,570},{180,510},a.GOLD,10)
            a.label(c,245,575,18,"e₁",a.MINT)
            a.label(c,185,510,18,"e₂",a.GOLD)
            if progress >= 1 {a.arrow_head(c,{680,500},{900,500},a.MINT,12)}
            if rise >= 1 {a.arrow_head(c,{900,500},{900,280},a.GOLD,12)}
        }
        if rise >= 1 {
            a.line(c,{680,500},{900,280},a.BLUE,3)
            a.dot(c,{900,280},7,a.BLUE)
        }
    case "angle":
		theta:=1.5*math.PI*t
		p:=a.Point{910+180*math.cos(theta),366-180*math.sin(theta)}
		a.line(c,{910,366},{1090,366},a.DIM,3)
		a.line(c,{910,366},p,a.GOLD,4)
		a.plot(c,arc,nil,0,theta,150,a.MINT,4)
		a.dot(c,p,7,a.GOLD)
		a.label(c,68,411,26,fmt.tprintf("θ = %.2f radians",theta),a.INK)
	case "function","limit":
		a.line(c,{670,550},{1160,550},a.DIM)
		a.line(c,{700,570},{700,175},a.DIM)
		a.plot(c,curve,nil,0,2,128,a.BLUE,4)
		x:=2*t
		if topic.visual_id=="limit" {
			x=1.5-1.4*(1-t)*(1-t)
			a.dot(c,{1015,358.75},10,a.INK)
		}
		p,_:=curve(x,nil)
		a.line(c,{p.x,550},p,a.GOLD,3)
		a.line(c,p,{700,p.y},a.MINT,3)
		a.dot(c,p,7,a.GOLD)
		a.label(c,68,411,24,fmt.tprintf("x = %.3f       x² = %.3f",x,x*x),a.INK)
	case: c.failed = true
	}
	a.rect(c,68,681,1144,3,a.GRID)
	a.rect(c,68,681,1144*t,3,a.MINT)
	clip_error := ui.pop_clip(c.window)
	for i in entry_count..<c.count {c.labels[i].clip = label_clip}
	return clip_error == .None && !c.failed
}

@(private)
arc :: proc(t:f64,_:rawptr) -> (a.Point,bool) {
	return {910+180*math.cos(t),366-180*math.sin(t)},true
}
@(private)
curve :: proc(x:f64,_:rawptr) -> (a.Point,bool) {
	return {700+210*x,550-85*x*x},true
}
