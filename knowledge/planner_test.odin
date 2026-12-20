#+test
package knowledge
import "core:testing"
@(test)
planner_failure_order :: proc(t: ^testing.T) {
 ts := [?]Topic{{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1},{id="c",narration="c",visual_id="c",duration_ms=1},{id="d",narration="d",visual_id="d",duration_ms=9223372036854775807}}
 es := [?]Edge{{"a","b",.Requires},{"a","c",.Requires},{"b","d",.Requires},{"c","missing",.Requires}}
 out: [4]Step; out[0].start_ms=42
 l,e:=plan({ts[:],es[:]},"a",nil,out[:])
 testing.expect(t,e.code==.DurationOverflow && e.id=="b" && e.edge_index == -1 && len(l.steps)==0 && out[0].start_ms==42)
 es[0],es[1]=es[1],es[0]
 l,e=plan({ts[:],es[:]},"a",nil,out[:])
 testing.expect(t,e.code==.MissingTopic && e.id=="c" && e.related=="missing" && e.edge_index==3 && len(l.steps)==0 && out[0].start_ms==42)
}
@(test)
math_and_history :: proc(t: ^testing.T) {
 examples := [?]string{"sine","正弦"," derivative ","微分","integral","積分"}
 for text in examples {_,ok:=demo(text); testing.expect(t,ok)}
 ts := [?]Topic{{id="estates",narration="Estates",visual_id="estates",duration_ms=1000},{id="assembly",narration="Assembly",visual_id="assembly",duration_ms=1000},{id="bastille",narration="Bastille",visual_id="bastille",duration_ms=1000},{id="enlightenment",narration="Ideas",visual_id="enlightenment",duration_ms=1000}}
 es := [?]Edge{{"assembly","estates",.Requires},{"assembly","bastille",.Precedes},{"enlightenment","assembly",.Influences},{"assembly","enlightenment",.Influences}}
 out: [4]Step; l,e:=compile({ts[:],es[:]},"assembly",nil,out[:]); testing.expect(t,e.code==.None && len(l.steps)==2)
 testing.expect(t,l.steps[0].topic.id=="estates" && l.steps[1].topic.id=="assembly" && es[1].kind==.Precedes && es[2].kind==.Influences && es[3].kind==.Influences)
 step,offset,ok:=cue_at(l,1250); testing.expect(t,ok && step.topic.id=="assembly" && offset==250)
}

@(test)
ascii_lookup_and_planner_errors :: proc(t: ^testing.T) {
 _,ok:=demo("　正弦　"); testing.expect(t,!ok)
 a := [?]string{"旋律"}; b := [?]string{"　旋律　"}
 ts := [?]Topic{{id="a",aliases=a[:],narration="a",visual_id="a",duration_ms=1},{id="b",aliases=b[:],narration="b",visual_id="b",duration_ms=1}}
 es := [?]Edge{{"a","b",.Requires},{"b","a",.Requires}}
 c := Catalog{ts[:],es[:]}
 id,e:=lookup(c,"　旋律　"); testing.expect(t,e.code==.None && id=="b")
 id,e=lookup(c," \t旋律\n"); testing.expect(t,e.code==.None && id=="a")
 out: [2]Step; out[0].start_ms=42
 _,e=plan(c,"a",nil,out[:]); testing.expect(t,e.code==.Cycle && e.edge_index==1 && e.id=="b" && e.related=="a" && out[0].start_ms==42)
 known := [?]string{"b"}
 l: Lesson
 l,e=plan(c,"a",known[:],out[:0]); testing.expect(t,e.code==.OutputTooSmall && out[0].start_ms==42)
 l,e=plan(c,"a",known[:],out[:1]); testing.expect(t,e.code==.None && len(l.steps)==1 && l.steps[0].topic.id=="a")
}
