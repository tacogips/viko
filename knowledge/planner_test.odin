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

@(test)
cue_rejects_invalid_intervals :: proc(t: ^testing.T) {
 steps := [?]Step{{topic=Topic{duration_ms=10},start_ms=5}}
 l := Lesson{steps=steps[:],total_ms=30}
 _,_,ok := cue_at(l,4); testing.expect(t,!ok)
 _,_,ok = cue_at(l,5); testing.expect(t,ok)
 _,_,ok = cue_at(l,15); testing.expect(t,!ok)
 steps[0].start_ms = min(i64)
 _,_,ok = cue_at(l,0); testing.expect(t,!ok)
 steps[0].start_ms = 0
 steps[0].topic.duration_ms = 0
 _,_,ok = cue_at(l,0); testing.expect(t,!ok)
}

@(test)
cue_gap_between_steps :: proc(t: ^testing.T) {
 steps := [?]Step{{topic=Topic{id="first",duration_ms=5},start_ms=0},{topic=Topic{id="second",duration_ms=5},start_ms=10}}
 l := Lesson{steps=steps[:],total_ms=15}
 step,offset,ok := cue_at(l,4); testing.expect(t,ok && step.topic.id == "first" && offset == 4)
 for time in ([3]i64{5,7,9}) {_,_,valid := cue_at(l,time); testing.expect(t,!valid)}
 step,offset,ok = cue_at(l,10); testing.expect(t,ok && step.topic.id == "second" && offset == 0)
}

@(test)
full_catalog_matrix_alias_boundaries :: proc(t: ^testing.T) {
 out: [16]Step
 l,e := compile(full_catalog(),"行列",nil,out[:])
 testing.expect(t,e.code == .None && len(l.steps) == 3 && l.total_ms == 12000)
 if e.code != .None || len(l.steps) != 3 {return}
 testing.expect(t,l.steps[0].topic.id == "coordinates" && l.steps[1].topic.id == "basis" && l.steps[2].topic.id == "matrix" && l.steps[2].topic.visual_id == "shear")
 times := [?]i64{0,2000,4000,11999,12000}
 ids := [?]string{"coordinates","basis","matrix","matrix",""}
 for time,i in times {
  step,_,ok := cue_at(l,time)
  testing.expect(t,ok == (i < 4) && step.topic.id == ids[i])
 }
}

@(test)
catalog_error_details :: proc(t: ^testing.T) {
 topics := [?]Topic{{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1}}
 c := Catalog{topics[:],nil}
 _,e := lookup(c,"  "); testing.expect(t,e.code == .UnknownText && e.id == "  " && e.edge_index == -1)
 out: [2]Step; out[0].start_ms = 42; out[1].start_ms = 43
 known := [?]string{"missing"}
 l: Lesson
 l,e = plan(c,"a",known[:],out[:]); testing.expect(t,e.code == .MissingTopic && e.id == "missing" && e.related == "" && e.edge_index == -1 && len(l.steps) == 0 && out[0].start_ms == 42 && out[1].start_ms == 43)
 topics[1].id = "a"
 _,e = lookup(c,"a"); testing.expect(t,e.code == .DuplicateID && e.id == "a" && e.related == "" && e.edge_index == -1)
 topics[1].id = "B"
 _,e = lookup(c,"a"); testing.expect(t,e.code == .InvalidTopic && e.id == "B" && e.related == "" && e.edge_index == -1)
 topics[1].id = "b"
 edges := [?]Edge{{"a","missing",.Precedes}}
 c.edges = edges[:]
 _,e = lookup(c,"a"); testing.expect(t,e.code == .MissingTopic && e.id == "a" && e.related == "missing" && e.edge_index == 0)
 edges[0].kind = Relation(99)
 _,e = lookup(c,"a"); testing.expect(t,e.code == .InvalidEdge && e.id == "a" && e.related == "missing" && e.edge_index == 0)
}

@(test)
planner_storage_and_diagnostics :: proc(t: ^testing.T) {
 topics := [?]Topic{{id="a",narration="A",visual_id="a",duration_ms=1}}
 c := Catalog{topics[:],nil}
 out: [2]Step
 out[0].start_ms = 42; out[1].start_ms = 43
 l,e := plan(c,"a",nil,nil)
 testing.expect(t,e.code == .OutputTooSmall && len(l.steps)==0 && l.target == "" && l.total_ms == 0 && e.id == "" && e.related == "" && e.edge_index == -1)
 l,e = plan(c,"a",nil,out[:])
 testing.expect(t,e.code == .None && len(l.steps)==1 && out[1].start_ms==43)
 out[0].start_ms = 42
 l,e = compile(c,"unknown",nil,out[:])
 testing.expect(t,e.code == .UnknownText && e.id == "unknown" && e.related == "" && e.edge_index == -1 && len(l.steps)==0 && out[0].start_ms==42 && out[1].start_ms==43)
 for bad in ([2]string{"", " a"}) {
  topics[0].id = bad
  _,e = lookup(c,"a")
  testing.expect(t,e.code == .InvalidTopic && e.id == bad && e.related == "" && e.edge_index == -1)
 }
 topics[0].id = "a"
 topics[0].narration = " "
 _,e = lookup(c,"a"); testing.expect(t,e.code == .InvalidTopic && e.id == "a" && e.edge_index == -1)
 topics[0].narration = "A"; topics[0].visual_id = " "
 _,e = lookup(c,"a"); testing.expect(t,e.code == .InvalidTopic && e.id == "a" && e.edge_index == -1)
 topics[0].visual_id = "a"
 aliases := [?]string{" "}; topics[0].aliases = aliases[:]
 _,e = lookup(c,"a"); testing.expect(t,e.code == .InvalidTopic && e.id == "a" && e.edge_index == -1)
}

@(test)
complete_catalog_paths :: proc(t: ^testing.T) {
 c := full_catalog()
 ids := [?]string{"angle","function","sine","limit","derivative","integral","taylor","coordinates","basis","matrix"}
 aliases := [?]string{"角度","関数","正弦","極限","微分","積分","Taylor series","coordinates","basis","行列"}
 orders := [?][6]string{{"angle","","","","",""},{"function","","","","",""},{"angle","function","sine","","",""},{"function","limit","","","",""},{"function","limit","derivative","","",""},{"function","limit","integral","","",""},{"angle","function","sine","limit","derivative","taylor"},{"coordinates","","","","",""},{"coordinates","basis","","","",""},{"coordinates","basis","matrix","","",""}}
 counts := [?]int{1,1,3,2,3,3,6,1,2,3}
 durations := [?]i64{1000,1000,2000,1500,2500,2500,12000,2000,2000,8000}
 visuals := [?]string{"angle","function","sine","limit","derivative","integral","taylor","coordinates","basis","shear"}
 for id,i in ids {
  for query in ([2]string{id,aliases[i]}) {
   out: [10]Step; for &slot in out {slot = Step{topic=Topic{id="sentinel", narration="sentinel", formula="sentinel", visual_id="sentinel", duration_ms=77}, start_ms=77}}
   l,e := compile(c,query,nil,out[:])
   testing.expect(t,e.code == .None && len(l.steps) == counts[i] && out[9].start_ms == 77)
   if e.code != .None || len(l.steps) != counts[i] {continue}
   testing.expect(t,&l.steps[0] == &out[0] && raw_data(l.target) == raw_data(c.topics[i].id))
   for slot in out[counts[i]:] {testing.expect(t,slot.topic.id == "sentinel" && slot.topic.narration == "sentinel" && slot.topic.formula == "sentinel" && slot.topic.visual_id == "sentinel" && slot.topic.duration_ms == 77 && slot.start_ms == 77)}
   start: i64 = 0
   for expected,j in orders[i][:counts[i]] {
    index_expected := 0
    for candidate,k in ids {if candidate == expected {index_expected = k; break}}
    s := l.steps[j]
    original := c.topics[index_expected]
    testing.expect(t,raw_data(s.topic.formula) == raw_data(original.formula) && raw_data(s.topic.narration) == raw_data(original.narration) && raw_data(s.topic.visual_id) == raw_data(original.visual_id) && raw_data(s.topic.aliases) == raw_data(original.aliases))
    testing.expect(t,s.topic.id == expected && s.topic.visual_id == visuals[index_expected] && s.start_ms == start && raw_data(s.topic.id) == raw_data(c.topics[index_expected].id))
    at,offset,ok := cue_at(l,start); testing.expect(t,ok && at.topic.id == expected && offset == 0)
    if start > 0 {before,_,valid := cue_at(l,start-1); testing.expect(t,valid && before.topic.id == orders[i][j-1])}
    start += durations[index_expected]
   }
   testing.expect(t,l.total_ms == start)
   last,offset,ok := cue_at(l,start-1); testing.expect(t,ok && last.topic.id == id && offset == durations[i]-1)
   _,_,ok = cue_at(l,start); testing.expect(t,!ok)
  }
 }
 id,e := lookup(c,"sin"); testing.expect(t,e.code == .None && id == "sine")
 out: [4]Step
 l,issue := compile(c,"sin",nil,out[:])
 testing.expect(t,issue.code == .None && len(l.steps) == 3 && l.target == "sine" && l.total_ms == 4000)
}

@(test)
endpoint_diagnostic_details :: proc(t: ^testing.T) {
 topics := [?]Topic{{id="a",narration="A",visual_id="a",duration_ms=1}}
 edges := [?]Edge{{"","a",.Requires}}
 c := Catalog{topics[:],edges[:]}
 cases := [?]struct {edge: Edge, code: Code}{{{"","a",.Requires},.InvalidEdge},{{"missing","a",.Requires},.MissingTopic},{{"a","",.Requires},.InvalidEdge},{{"a","missing",.Influences},.MissingTopic},{{"a","missing",.Requires},.MissingTopic}}
 aliases := [?]string{"kept"}
 sentinel := Step{topic=Topic{id="old", aliases=aliases[:], narration="narration", formula="formula", visual_id="visual", duration_ms=99}, start_ms=42}
 for item in cases {
  edges[0] = item.edge
  out := [1]Step{sentinel}
  l,e := plan(c,"a",nil,out[:])
  testing.expect(t,e.code == item.code && e.id == item.edge.from && e.related == item.edge.to && e.edge_index == 0 && l.target == "" && len(l.steps) == 0 && l.total_ms == 0)
  s := out[0]
  testing.expect(t,s.topic.id == sentinel.topic.id && raw_data(s.topic.aliases) == raw_data(sentinel.topic.aliases) && len(s.topic.aliases) == 1 && s.topic.aliases[0] == "kept" && s.topic.narration == sentinel.topic.narration && s.topic.formula == sentinel.topic.formula && s.topic.visual_id == sentinel.topic.visual_id && s.topic.duration_ms == sentinel.topic.duration_ms && s.start_ms == sentinel.start_ms)
 }
}

@(test)
math_catalog_paths_match_full_catalog :: proc(t: ^testing.T) {
 for id in ([7]string{"angle", "function", "sine", "limit", "derivative", "integral", "taylor"}) {
  a, b: [6]Step
  x, ex := compile(math_catalog(), id, nil, a[:])
  y, ey := compile(full_catalog(), id, nil, b[:])
  if !testing.expect(t, ex.code == .None && ey.code == .None && len(x.steps) == len(y.steps) && x.total_ms == y.total_ms) {continue}
  for step, i in x.steps {
   other := y.steps[i]
   testing.expect(t, step.topic.id == other.topic.id && step.topic.visual_id == other.topic.visual_id && step.topic.duration_ms == other.topic.duration_ms && step.start_ms == other.start_ms)
  }
 }
}

@(test)
compile_disposable_inputs :: proc(t: ^testing.T) {
 query := [6]u8{'m','a','t','r','i','x'}
 known_bytes := [11]u8{'c','o','o','r','d','i','n','a','t','e','s'}
 known := [1]string{string(known_bytes[:])}
 out: [4]Step
 out[2] = Step{topic=Topic{id="tail", formula="tail"}, start_ms=99}
 c := full_catalog()
 l,e := compile(c,string(query[:]),known[:],out[:])
 if !testing.expect(t,e.code == .None && len(l.steps) == 2) {return}
 testing.expect(t,&l.steps[0] == &out[0] && raw_data(l.target) == raw_data(c.topics[9].id))
 for &ch in query {ch='x'}
 for &ch in known_bytes {ch='x'}
 testing.expect(t,l.target == "matrix" && out[2].topic.id == "tail" && out[2].topic.formula == "tail" && out[2].start_ms == 99)
 step,offset,ok := cue_at(l,2000)
 testing.expect(t,ok && step.topic.id == "matrix" && offset == 0 && raw_data(step.topic.formula) == raw_data(c.topics[9].formula))
}

@(test)
planner_failure_preserves_complete_storage :: proc(t: ^testing.T) {
 aliases := [?]string{"kept"}
 sentinel := Step{topic=Topic{id="old", aliases=aliases[:], narration="narration", formula="formula", visual_id="visual", duration_ms=99}, start_ms=42}
 topics := [?]Topic{{id="root", narration="root", visual_id="root", duration_ms=1}, {id="child", narration="child", visual_id="child", duration_ms=1}}
 edges := [?]Edge{{"root", "child", .Requires}, {"root", "missing", .Requires}}
 c := Catalog{topics[:], edges[:]}
 out := [2]Step{sentinel, sentinel}
 l,e := plan(c,"root",nil,out[:])
 testing.expect(t,e.code == .MissingTopic && e.id == "root" && e.related == "missing" && e.edge_index == 1)
 testing.expect(t,l.target == "" && len(l.steps) == 0 && l.total_ms == 0)
 for s in out {testing.expect(t,s.topic.id == sentinel.topic.id && raw_data(s.topic.aliases) == raw_data(sentinel.topic.aliases) && len(s.topic.aliases) == 1 && s.topic.aliases[0] == "kept" && s.topic.narration == sentinel.topic.narration && s.topic.formula == sentinel.topic.formula && s.topic.visual_id == sentinel.topic.visual_id && s.topic.duration_ms == sentinel.topic.duration_ms && s.start_ms == sentinel.start_ms)}
 c.edges = edges[:1]
 known := [?]string{"missing"}
 for scenario in 0..<3 {
  if scenario == 0 {l,e = compile(c,"unknown",nil,out[:])}
  if scenario == 1 {l,e = plan(c,"root",known[:],out[:])}
  if scenario == 2 {c.edges = edges[:]; l,e = plan(c,"root",nil,out[:])}
  expected := Code.MissingTopic
  if scenario == 0 {expected = .UnknownText}
  testing.expect(t,e.code == expected && l.target == "" && len(l.steps) == 0 && l.total_ms == 0)
  for s in out {testing.expect(t,s.topic.id == sentinel.topic.id && raw_data(s.topic.aliases) == raw_data(sentinel.topic.aliases) && len(s.topic.aliases) == 1 && s.topic.aliases[0] == "kept" && s.topic.narration == sentinel.topic.narration && s.topic.formula == sentinel.topic.formula && s.topic.visual_id == sentinel.topic.visual_id && s.topic.duration_ms == sentinel.topic.duration_ms && s.start_ms == sentinel.start_ms)}
 }
 c.edges = edges[:1]
 l,e = plan(c,"root",nil,out[:1])
 testing.expect(t,e.code == .OutputTooSmall && e.id == "" && e.related == "" && e.edge_index == -1 && l.target == "" && len(l.steps) == 0 && l.total_ms == 0)
 for s in out {testing.expect(t,s.topic.id == sentinel.topic.id && raw_data(s.topic.aliases) == raw_data(sentinel.topic.aliases) && len(s.topic.aliases) == 1 && s.topic.aliases[0] == "kept" && s.topic.narration == sentinel.topic.narration && s.topic.formula == sentinel.topic.formula && s.topic.visual_id == sentinel.topic.visual_id && s.topic.duration_ms == sentinel.topic.duration_ms && s.start_ms == sentinel.start_ms)}
}

@(test)
taylor_catalog_plans :: proc(t:^testing.T) {
 for c in ([2]Catalog{math_catalog(),full_catalog()}) {
  for query in ([5]string{"taylor","Taylor series","テイラー展開","マクローリン展開","sine polynomial"}) {
   id,e:=lookup(c,query)
   testing.expect(t,e.code==.None && id=="taylor")
  }
  known_cases := [?][2]string{{"",""},{"sine",""},{"derivative",""},{"sine","derivative"},{"taylor",""}}
  expected := [?][6]string{{"angle","function","sine","limit","derivative","taylor"},{"function","limit","derivative","taylor","",""},{"angle","function","sine","taylor","",""},{"taylor","","","","",""},{}}
  counts := [?]int{6,4,4,1,0}
  for &known,i in known_cases {
   n:=0
   for id in known {if id!="" {n+=1}}
   out:[7]Step
   l,e:=compile(c,"taylor",known[:n],out[:])
   if !testing.expect(t,e.code==.None && len(l.steps)==counts[i]) {continue}
   for step,j in l.steps {testing.expect(t,step.topic.id==expected[i][j])}
  }
 }
}
