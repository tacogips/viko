#+build darwin
package lesson

import a "../animation"
import k "../knowledge"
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
	return k.compile(k.math_catalog(),query,known,output)
}

// The caller retains both the lesson storage and the canvas label buffer.
sample :: proc(c:^a.Canvas, lesson:k.Lesson, ms:i64) -> bool {
	step,local,ok:=k.cue_at(lesson,ms)
	if !ok || c==nil || c.window==nil || c.bounds.width<=0 || c.bounds.height<=0 {return false}
	topic:=step.topic
	if v,found:=a.resolve(topic.visual_id);found {
		return a.sample(c,v,u64(local),u64(topic.duration_ms))
	}
	t:=f64(local)/f64(topic.duration_ms)
	a.rect(c,0,0,1280,720,a.BG)
	a.label(c,68,54,17,"V I K O     /     F O U N D A T I O N S",a.MINT)
	a.label(c,68,115,38,topic.narration,a.INK)
	a.label(c,68,350,48,topic.formula,a.MINT)
	switch topic.visual_id {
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
	case: return false
	}
	a.rect(c,68,681,1144,3,a.GRID)
	a.rect(c,68,681,1144*t,3,a.MINT)
	return !c.failed
}

@(private)
arc :: proc(t:f64,_:rawptr) -> (a.Point,bool) {
	return {910+180*math.cos(t),366-180*math.sin(t)},true
}
@(private)
curve :: proc(x:f64,_:rawptr) -> (a.Point,bool) {
	return {700+210*x,550-85*x*x},true
}
