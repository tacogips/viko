package knowledge


Relation :: enum { Requires, Precedes, Influences }
Code :: enum { None, LimitExceeded, InvalidTopic, DuplicateID, AmbiguousKey, InvalidEdge, MissingTopic, UnknownText, Cycle, DurationOverflow, OutputTooSmall }
Topic :: struct { id: string, aliases: []string, narration, formula, visual_id: string, duration_ms: i64 }
Edge :: struct { from, to: string, kind: Relation }
Catalog :: struct { topics: []Topic, edges: []Edge }
Step :: struct { topic: Topic, start_ms: i64 }
Lesson :: struct { target: string, steps: []Step, total_ms: i64 }
Issue :: struct { code: Code, id, related: string, edge_index: int }
@(private)
issue :: proc(c: Code, id: string = "", related: string = "", edge: int = -1) -> Issue { return {c,id,related,edge} }
@(private)
ascii_space :: proc(c: u8) -> bool { return c == ' ' || (c >= 9 && c <= 13) }
@(private)
trim :: proc(s: string) -> string {
 start := 0; end := len(s)
 for start < end && ascii_space(s[start]) { start += 1 }
 for end > start && ascii_space(s[end-1]) { end -= 1 }
 return s[start:end]
}
@(private)
normalized_equal :: proc(aa,bb: string) -> bool {
 a:=trim(aa); b:=trim(bb)
 if len(a)!=len(b) {return false}
 for i in 0..<len(a) { x:=a[i]; y:=b[i]; if x >= 'A' && x <= 'Z' {x+=32}; if y >= 'A' && y <= 'Z' {y+=32}; if x!=y {return false} }
 return true
}
@(private)
index :: proc(c: Catalog, id: string) -> int { for t,i in c.topics {if t.id==id {return i}}; return -1 }
@(private)
key :: proc(t: Topic, i: int) -> string { if i==0 {return t.id}; return t.aliases[i-1] }
@(private)
validate :: proc(c: Catalog) -> Issue {
 if len(c.topics)>256 || len(c.edges)>1024 {return issue(.LimitExceeded)}
 for edge,i in c.edges {
  if len(edge.from)>256 || len(edge.to)>256 {return issue(.LimitExceeded,edge.from,edge.to,i)}
 }
 for t in c.topics { if len(t.aliases)>16 || len(t.id)>256 {return issue(.LimitExceeded,t.id)}; for a in t.aliases {if len(a)>256 {return issue(.LimitExceeded,t.id)}} }
 for t in c.topics {
  if len(t.id)==0 || trim(t.id)!=t.id || len(trim(t.narration))==0 || len(trim(t.visual_id))==0 || t.duration_ms<=0 {return issue(.InvalidTopic,t.id)}
  for ch in t.id {if ch >= 'A' && ch <= 'Z' {return issue(.InvalidTopic,t.id)}}
  for a in t.aliases {if len(trim(a))==0 {return issue(.InvalidTopic,t.id)}}
 }
 for t,i in c.topics {for j in 0..<i {if t.id==c.topics[j].id {return issue(.DuplicateID,t.id)}}}
 for t,i in c.topics {
  for other in c.topics[:i] {
   for a in 0..=len(t.aliases) {
    for b in 0..=len(other.aliases) {
     if normalized_equal(key(t,a),key(other,b)) {return issue(.AmbiguousKey,t.id,other.id)}
    }
   }
  }
 }
 for e,i in c.edges {
  if int(e.kind)<0 || int(e.kind)>2 || len(trim(e.from))==0 || len(trim(e.to))==0 {return issue(.InvalidEdge,e.from,e.to,i)}
  if index(c,e.from)<0 || (e.kind != .Requires && index(c,e.to)<0) {return issue(.MissingTopic,e.from,e.to,i)}
 }
 return issue(.None)
}
lookup :: proc(c: Catalog, text: string) -> (string, Issue) {
 if len(text)>256 {return "",issue(.LimitExceeded)}
 err:=validate(c); if err.code != .None {return "",err}
 if len(trim(text))>0 {for t in c.topics {for i in 0..=len(t.aliases) {if normalized_equal(text,key(t,i)) {return t.id,issue(.None)}}}}
 return "",issue(.UnknownText,text)
}
@(private)
within_limits :: proc(known: []string) -> bool {
 if len(known)>256 {return false}
 for id in known {if len(id)>256 {return false}}
 return true
}

plan :: proc(c: Catalog, target: string, known: []string, out: []Step) -> (Lesson, Issue) {
 if len(target)>256 || !within_limits(known) {return {},issue(.LimitExceeded)}
 err:=validate(c)
 if err.code != .None {return {},err}
 return traverse(c,target,known,out)
}

// Validate and resolve the text once, before entering the same traversal
// used by the direct-ID planner. Validation includes pairwise alias checks.
compile :: proc(c: Catalog, text: string, known: []string, out: []Step) -> (Lesson, Issue) {
 if !within_limits(known) {return {},issue(.LimitExceeded)}
 id,err:=lookup(c,text)
 if err.code != .None {return {},err}
 return traverse(c,id,known,out)
}

// Marks represent unseen, currently visiting and completed (including known).
// Only publish the postorder after checking every reachable edge and duration.
@(private)
traverse :: proc(c: Catalog, target: string, known: []string, out: []Step) -> (Lesson, Issue) {
 root:=index(c,target); if root<0 {return {},issue(.MissingTopic,target)}
 marks: [256]u8
 for k in known {i:=index(c,k); if i<0 {return {},issue(.MissingTopic,k)}; marks[i]=2}
 nodes: [256]int; next: [256]int; order: [256]int; depth:=0; count:=0; total:i64=0
 if marks[root]==0 {nodes[0]=root; marks[root]=1; depth=1}
 for depth>0 {
  pos:=depth-1; n:=nodes[pos]; found:=false
  for next[pos]<len(c.edges) {
   ei:=next[pos]; next[pos]+=1; e:=c.edges[ei]
   if e.kind != .Requires || e.from != c.topics[n].id {continue}
   child:=index(c,e.to); if child<0 {return {},issue(.MissingTopic,e.from,e.to,ei)}
   if marks[child]==1 {return {},issue(.Cycle,e.from,e.to,ei)}
   if marks[child]==0 {nodes[depth]=child; next[depth]=0; marks[child]=1; depth+=1; found=true; break}
  }
  if found {continue}
  duration:=c.topics[n].duration_ms
  if total > max(i64)-duration {return {},issue(.DurationOverflow,c.topics[n].id)}
  total+=duration; order[count]=n; count+=1; marks[n]=2; depth-=1
 }
 if len(out)<count {return {},issue(.OutputTooSmall)}
 start:i64=0; for i in 0..<count {t:=c.topics[order[i]]; out[i]=Step{t,start}; start+=t.duration_ms}
 return {c.topics[root].id,out[:count],total},issue(.None)
}

cue_at :: proc(l: Lesson, time_ms: i64) -> (Step,i64,bool) {
 if time_ms<0 || time_ms>=l.total_ms || len(l.steps)==0 {return {},0,false}
 lo:=0; hi:=len(l.steps); for lo+1<hi {mid:=(lo+hi)/2; if l.steps[mid].start_ms<=time_ms {lo=mid} else {hi=mid}}
 step:=l.steps[lo]
 if step.start_ms<0 || step.start_ms>time_ms || step.topic.duration_ms<=0 {return {},0,false}
 local:=time_ms-step.start_ms
 if local>=step.topic.duration_ms {return {},0,false}
 return step,local,true
}
@(private)
angles := [?]string{"角度"}
@(private)
functions := [?]string{"関数"}
@(private)
sines := [?]string{"正弦","sin"}
@(private)
limits := [?]string{"極限"}
@(private)
derivatives := [?]string{"微分"}
@(private)
integrals := [?]string{"積分"}
@(private)
taylors := [?]string{"Taylor series","テイラー展開","マクローリン展開","sine polynomial"}
@(private)
matrix_aliases := [?]string{"行列"}
@(private)
pythagoras_aliases := [?]string{"Pythagorean theorem","三平方の定理","ピタゴラスの定理"}
@(private)
topics := [?]Topic{
 {"angle",angles[:],"Measure a turn in radians.","θ = s/r","angle",1000},
 {"function",functions[:],"Map each input to one output.","y = f(x)","function",1000},
 {"sine",sines[:],"Read the vertical coordinate on the unit circle.","y = sin θ","sine",2000},
 {"limit",limits[:],"Follow the output as the input approaches a point.","limₓ→ₐ f(x)","limit",1500},
 {"derivative",derivatives[:],"Take the limit of secant slopes.","limₕ→₀ (f(x+h)−f(x))/h","derivative",2500},
 {"integral",integrals[:],"Refine a sum of signed areas.","∫ₐᵇ f(x) dx","integral",2500},
 {"taylor",taylors[:],"Approximate sine with odd powers.","sin x ≈ x − x³/6 + x⁵/120 − x⁷/5040","taylor",12000},
 {"coordinates",nil,"Locate a vector by its coordinates.","v = (2,2)","coordinates",2000},
 {"basis",nil,"Build a vector from basis directions.","v = 2e₁ + 2e₂","basis",2000},
 {"matrix",matrix_aliases[:],"Transform the basis directions.","Av = 2Ae₁ + 2Ae₂","shear",8000},
 {"pythagoras",pythagoras_aliases[:],"Prove the theorem by area.","a² + b² = c²","pythagoras",12000},
}
@(private)
edges := [?]Edge{{"sine","angle",.Requires},{"sine","function",.Requires},{"limit","function",.Requires},{"derivative","limit",.Requires},{"integral","limit",.Requires},{"taylor","sine",.Requires},{"taylor","derivative",.Requires},{"matrix","basis",.Requires},{"matrix","coordinates",.Requires},{"basis","coordinates",.Requires},{"pythagoras","angle",.Requires}}
math_catalog :: proc() -> Catalog {return {topics[:7],edges[:7]}}
full_catalog :: proc() -> Catalog {return {topics[:],edges[:]}}
demo :: proc(text: string) -> (string,bool) { storage: [7]Step; l,e:=compile(math_catalog(),text,nil,storage[:]); if e.code==.None && (l.target=="sine" || l.target=="derivative" || l.target=="integral") {return l.steps[len(l.steps)-1].topic.visual_id,true}; return "",false }
