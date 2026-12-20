#+test
#+build darwin
package lesson

import "core:testing"
import k "../knowledge"
import a "../animation"
import ui "gekko:ui"
import gp "gekko:scene_paint"

@(test)
seek_in_compiled_explanations :: proc(t:^testing.T) {
	defer free_all(context.temp_allocator)
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	steps:[16]k.Step
	for query in ([5]string{"正弦を説明して","Explain derivative","積分を可視化して","微分","Visualize integral"}) {
		l,e:=explain(query,nil,steps[:])
		if !testing.expect(t,e.code==.None && len(l.steps)==3) {return}
		for i in ([4]int{2,0,1,2}) {
			labels:[64]gp.Label
			c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=2}
			testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
			testing.expect(t,sample(&c,l,l.steps[i].start_ms))
			_,err:=ui.commit_frame(&w)
			testing.expect(t,err==.None && c.count>=3)
			testing.expect(t,!sample(&c,l,l.total_ms))
		}
	}
	known:=[1]string{"limit"}
	short,e:=explain("微分",known[:],steps[:])
	testing.expect(t,e.code==.None && len(short.steps)==1)
	_,bad:=explain("Explain derivative and integral",nil,steps[:])
	testing.expect(t,bad.code==.UnknownText)
}

@(test)
relation_diagram :: proc(t:^testing.T) {
	w:ui.Window
	ui.window_init(&w)
	defer ui.window_close(&w)
	labels:[64]gp.Label
	c:=a.Canvas{window=&w,labels=labels[:],bounds={0,0,640,360},scale=1}
	testing.expect(t,ui.begin_frame(&w,c.bounds)==.None)
	testing.expect(t,relations(&c,k.math_catalog(),"Dependencies",1250,1500))
	_,err:=ui.commit_frame(&w)
	testing.expect(t,err==.None && c.count>6)
}
