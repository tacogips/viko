#+test
package knowledge
import "core:testing"

@(test)
independent_diamond_and_cut :: proc(t: ^testing.T) {
 ts := [?]Topic{{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1},{id="c",narration="c",visual_id="c",duration_ms=1},{id="d",narration="d",visual_id="d",duration_ms=1}}
 es := [?]Edge{{"a","b",.Requires},{"a","c",.Requires},{"b","d",.Requires},{"c","d",.Requires}}
 out: [4]Step
 l,e := plan({ts[:],es[:]},"a",nil,out[:])
 if testing.expect(t,e.code == .None && len(l.steps)==4) { testing.expect(t,l.steps[0].topic.id=="d" && l.steps[1].topic.id=="b" && l.steps[2].topic.id=="c" && l.steps[3].topic.id=="a") }
 es[2].to="missing"
 known := [?]string{"b"}
 l,e=plan({ts[:],es[:]},"a",known[:],out[:])
 testing.expect(t,e.code==.None && len(l.steps)==3 && l.steps[0].topic.id=="d")
 out[0].start_ms=99
 _,e=plan({ts[:],es[:]},"a",nil,out[:])
 testing.expect(t,e.code==.MissingTopic && e.edge_index==2 && out[0].start_ms==99)
}
@(test)
independent_demo_and_seek :: proc(t: ^testing.T) {
 inputs := [?]string{"正弦","微分","積分"}; expected := [?]string{"sine","derivative","integral"}
 for s,i in inputs {cue,ok:=demo(s); testing.expect(t,ok && cue==expected[i])}
 _,ok:=demo("$(touch /tmp/viko-unwanted)"); testing.expect(t,!ok)
 out:[6]Step; l,e:=compile(math_catalog()," SINE ",nil,out[:]); testing.expect(t,e.code==.None && l.total_ms==4000)
 times := [?]i64{-1,0,999,1000,1999,2000,3999,4000}
 want := [?]string{"","angle","angle","function","function","sine","sine",""}
 for ms,i in times {s,_,valid:=cue_at(l,ms); testing.expect(t,valid==(want[i]!="") && s.topic.id==want[i])}
}

@(test)
independent_ambiguity_and_overflow :: proc(t: ^testing.T) {
 aliases := [?]string{"  SHARED "}
 other := [?]string{"shared"}
 ts := [?]Topic{{id="a", aliases=aliases[:], narration="a", visual_id="a", duration_ms=1}, {id="b", aliases=other[:], narration="b", visual_id="b", duration_ms=1}}
 _, e := lookup({ts[:], nil}, "a")
 testing.expect(t, e.code == .AmbiguousKey)
 ts[0].aliases=nil; ts[1].aliases=nil
 ts[0].duration_ms=9223372036854775807
 es := [?]Edge{{"a", "b", .Requires}}
 out: [2]Step
 out[0].start_ms=73
 _, e=plan({ts[:],es[:]}, "a", nil, out[:])
 testing.expect(t,e.code == .DurationOverflow && out[0].start_ms == 73)
}
