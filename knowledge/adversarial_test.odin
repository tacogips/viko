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

@(test)
limits_and_preservation :: proc(t: ^testing.T) {
 known: [257]string
 for &k in known {k="angle"}
 out: [3]Step
 for &s in out {s.start_ms=77}
 l,e:=compile(math_catalog(),"unknown",known[:],out[:])
 testing.expect(t,e.code==.LimitExceeded && l.target=="" && len(l.steps)==0 && l.total_ms==0)
 // Angle is already known. Only function and sine occupy output slots.
 _,e=compile(math_catalog(),"sine",known[:256],out[:1])
 testing.expect(t,e.code==.OutputTooSmall)
 for s in out {testing.expect(t,s.start_ms==77)}
 l,e=compile(math_catalog(),"sine",known[:256],out[:2])
 testing.expect(t,e.code==.None && len(l.steps)==2 && l.steps[0].topic.id=="function" && l.steps[1].topic.id=="sine")
 ts: [256]Topic
 es: [255]Edge
 ids: [256]string
 // Reuse distinct stable IDs from a fixed byte array without allocating.
 bytes: [256][2]u8
 for i in 0..<256 {bytes[i][0]=u8(i/16)+'a'; bytes[i][1]=u8(i%16)+'a'; ids[i]=string(bytes[i][:]); ts[i]=Topic{id=ids[i],narration="x",visual_id="x",duration_ms=1}}
 for i in 0..<255 {es[i]=Edge{ids[i],ids[i+1],.Requires}}
 steps: [256]Step
 l,e=plan({ts[:],es[:]},ids[0],nil,steps[:])
 testing.expect(t,e.code==.None && len(l.steps)==256 && l.steps[0].topic.id==ids[255])
 ts[255].duration_ms=9223372036854775807
 l,e=plan({ts[255:],nil},ids[255],nil,steps[:])
 testing.expect(t,e.code==.None && l.total_ms==9223372036854775807)
}

@(test)
independent_mixed_fault_order_and_atomicity :: proc(t: ^testing.T) {
 topics := [?]Topic{{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1},{id="c",narration="c",visual_id="c",duration_ms=1},{id="d",narration="d",visual_id="d",duration_ms=9223372036854775807}}
 edges := [?]Edge{{"a","b",.Requires},{"a","c",.Requires},{"b","d",.Requires},{"c","missing",.Requires}}
 out: [4]Step
 for &s in out {s = Step{topic=Topic{id="sentinel"},start_ms=91}}
 lesson, issue := plan({topics[:],edges[:]},"a",nil,out[:])
 testing.expect(t,issue.code==.DurationOverflow && issue.id=="b" && issue.related=="" && issue.edge_index == -1)
 testing.expect(t,lesson.target=="" && len(lesson.steps)==0 && lesson.total_ms==0)
 for s in out {testing.expect(t,s.topic.id=="sentinel" && s.start_ms==91)}
 edges[0], edges[1] = edges[1], edges[0]
 lesson, issue = plan({topics[:],edges[:]},"a",nil,out[:])
 testing.expect(t,issue.code==.MissingTopic && issue.id=="c" && issue.related=="missing" && issue.edge_index==3)
 testing.expect(t,lesson.target=="" && len(lesson.steps)==0 && lesson.total_ms==0)
 for s in out {testing.expect(t,s.topic.id=="sentinel" && s.start_ms==91)}
}

@(test)
lesson_sequences_and_independence :: proc(t: ^testing.T) {
 inputs := [?]string{"derivative", "微分", "integral", "積分"}
 targets := [?]string{"derivative", "derivative", "integral", "integral"}
 first, second: [6]Step
 for input, i in inputs {
  lesson, err := compile(math_catalog(), input, nil, first[:])
  if !testing.expect(t, err.code == .None && len(lesson.steps) == 3) {continue}
  testing.expect(t, lesson.steps[0].topic.id == "function" && lesson.steps[1].topic.id == "limit" && lesson.steps[2].topic.id == targets[i])
  for step in lesson.steps {testing.expect(t, len(step.topic.narration)>0 && len(step.topic.formula)>0 && step.topic.visual_id==step.topic.id && step.topic.duration_ms>0)}
  saved := lesson.steps[2]
  _, other_err := compile(math_catalog(), "sine", nil, second[:])
  testing.expect(t, other_err.code == .None && lesson.steps[2].topic.id == saved.topic.id && lesson.steps[2].start_ms == saved.start_ms)
 }
 known := [?]string{"derivative"}
 lesson, err := compile(math_catalog(), "derivative", known[:], first[:])
 _, _, ok := cue_at(lesson, 0)
 testing.expect(t, err.code == .None && len(lesson.steps)==0 && lesson.total_ms==0 && !ok)
}

@(test)
extra_limits :: proc(t: ^testing.T) {
 ts: [257]Topic
 _, e := lookup({ts[:],nil}, "x")
 testing.expect(t,e.code == .LimitExceeded)
 topic := Topic{id="a",narration="a",visual_id="a",duration_ms=1}
 topics := [?]Topic{topic}
 edges: [1025]Edge
 for &edge in edges {edge=Edge{"a","a",.Influences}}
 _, e = lookup({topics[:],edges[:1024]}, "a")
 testing.expect(t,e.code == .None)
 _, e = lookup({topics[:],edges[:]}, "a")
 testing.expect(t,e.code == .LimitExceeded)
 aliases: [17]string
 for &alias in aliases {alias="alias"}
 topics[0].aliases=aliases[:16]
 _, e = lookup({topics[:],nil}, "a")
 testing.expect(t,e.code == .None)
 topics[0].aliases=aliases[:]
 _, e = lookup({topics[:],nil}, "a")
 testing.expect(t,e.code == .LimitExceeded)
 bytes: [257]u8
 for &b in bytes {b='x'}
 topics[0].aliases=nil
 topics[0].id=string(bytes[:256])
 _, e = lookup({topics[:],nil}, string(bytes[:256]))
 testing.expect(t,e.code == .None)
 _, e = lookup({topics[:],nil}, string(bytes[:]))
 testing.expect(t,e.code == .LimitExceeded)
 topics[0].id=string(bytes[:])
 _, e = lookup({topics[:],nil}, "a")
 testing.expect(t,e.code == .LimitExceeded)
}

@(test)
independent_reordered_diamond_with_duplicate_edge :: proc(t: ^testing.T) {
 topics := [?]Topic{{id="d",narration="d",visual_id="d",duration_ms=1},{id="c",narration="c",visual_id="c",duration_ms=1},{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1}}
 edges := [?]Edge{{"a","c",.Requires},{"a","b",.Requires},{"c","d",.Requires},{"c","d",.Requires},{"b","d",.Requires}}
 out: [4]Step
 lesson, issue := plan({topics[:],edges[:]},"a",nil,out[:])
 if testing.expect(t,issue.code == .None && len(lesson.steps)==4) {
  expected := [?]string{"d","c","b","a"}
  for step, i in lesson.steps {testing.expect(t,step.topic.id==expected[i] && step.start_ms==i64(i))}
 }
}

@(test)
exact_lessons_and_seeks :: proc(t: ^testing.T) {
 inputs := [?]string{"sine","正弦","sin","derivative","微分","integral","積分"}
 expected := [?][3]Topic{
  {{id="angle",narration="Measure a turn in radians.",formula="θ = s/r",visual_id="angle",duration_ms=1000},{id="function",narration="Map each input to one output.",formula="y = f(x)",visual_id="function",duration_ms=1000},{id="sine",narration="Read the vertical coordinate on the unit circle.",formula="y = sin θ",visual_id="sine",duration_ms=2000}},
  {}, {},
  {{id="function",narration="Map each input to one output.",formula="y = f(x)",visual_id="function",duration_ms=1000},{id="limit",narration="Follow the output as the input approaches a point.",formula="limₓ→ₐ f(x)",visual_id="limit",duration_ms=1500},{id="derivative",narration="Take the limit of secant slopes.",formula="limₕ→₀ (f(x+h)−f(x))/h",visual_id="derivative",duration_ms=2500}},
  {},
  {{id="function",narration="Map each input to one output.",formula="y = f(x)",visual_id="function",duration_ms=1000},{id="limit",narration="Follow the output as the input approaches a point.",formula="limₓ→ₐ f(x)",visual_id="limit",duration_ms=1500},{id="integral",narration="Refine a sum of signed areas.",formula="∫ₐᵇ f(x) dx",visual_id="integral",duration_ms=2500}},
  {},
 }
 expected[1]=expected[0]; expected[2]=expected[0]; expected[4]=expected[3]; expected[6]=expected[5]
 out: [3]Step
 for input,i in inputs {
  l,e:=compile(math_catalog(),input,nil,out[:]); if !testing.expect(t,e.code==.None && len(l.steps)==3) {continue}
  start:i64=0
  for step,j in l.steps {
   x:=expected[i][j]; a:=step.topic
   testing.expect(t,a.id==x.id && a.narration==x.narration && a.formula==x.formula && a.visual_id==x.visual_id && a.duration_ms==x.duration_ms && step.start_ms==start)
   s,offset,ok:=cue_at(l,start); testing.expect(t,ok && s.topic.id==x.id && offset==0)
   s,offset,ok=cue_at(l,start+x.duration_ms-1); testing.expect(t,ok && s.topic.id==x.id && offset==x.duration_ms-1)
   start+=x.duration_ms
  }
  testing.expect(t,l.total_ms==start)
  s,offset,ok:=cue_at(l,1); testing.expect(t,ok && s.topic.id==expected[i][0].id && offset==1)
  s,offset,ok=cue_at(l,start); testing.expect(t,!ok && s.topic.id=="" && offset==0)
  cue,valid:=demo(input); testing.expect(t,valid && cue==expected[i][2].visual_id)
 }
 invalid := [?]string{"", "angle"}
 for input in invalid {cue,ok:=demo(input); testing.expect(t,!ok && cue=="")}
 s,offset,ok:=cue_at({},0); testing.expect(t,!ok && s.topic.id=="" && offset==0)
}

@(test)
validation_and_unreachable_cycle :: proc(t: ^testing.T) {
 ts := [?]Topic{{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1}}
 es := [?]Edge{{"b","b",.Requires}}
 out:[2]Step
 l,e:=plan({ts[:],es[:]},"a",nil,out[:]); testing.expect(t,e.code==.None && len(l.steps)==1)
 _,e=plan({ts[:],es[:]},"b",nil,out[:]); testing.expect(t,e.code==.Cycle && e.id=="b" && e.related=="b" && e.edge_index==0)
 _,e=plan({ts[:],nil},"missing",nil,out[:]); testing.expect(t,e.code==.MissingTopic && e.id=="missing" && e.related=="" && e.edge_index == -1)
 ts[0].duration_ms=0
 _,e=plan({ts[:],nil},"a",nil,out[:]); testing.expect(t,e.code==.InvalidTopic && e.id=="a" && e.related=="" && e.edge_index == -1)
 ts[0].duration_ms=1; es[0]=Edge{"a","",.Requires}
 _,e=plan({ts[:],es[:]},"a",nil,out[:]); testing.expect(t,e.code==.InvalidEdge && e.id=="a" && e.related=="" && e.edge_index==0)
}
