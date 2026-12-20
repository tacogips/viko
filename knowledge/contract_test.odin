#+test
package knowledge

import "core:testing"

@(test)
host_contract :: proc(t:^testing.T) {
	storage:[16]Step
	lesson,issue:=compile(math_catalog(),"正弦",nil,storage[:])
	testing.expect_value(t,int(issue.code),0)
	if !testing.expect_value(t,len(lesson.steps),3) {return}
	first,_,_:=cue_at(lesson,0)
	last,local,ok:=cue_at(lesson,2000)
	testing.expect(t,first.topic.id=="angle" && last.topic.visual_id=="sine" && local==0 && ok)
	_,_,after:=cue_at(lesson,lesson.total_ms)
	testing.expect(t,!after)
}

// Exhaust the known-topic subsets with two edge orders and two storage
// orders. Compute the expected sequence directly from the four-node graph.
@(test)
all_diamond_cuts :: proc(t:^testing.T) {
	for reverse in ([2]bool{false,true}) {
		left,right:="b","c"
		if reverse {left,right=right,left}
		links:=[5]Edge{{"a",left,.Requires},{"a",right,.Requires},{"b","d",.Requires},{"c","d",.Requires},{"a",left,.Requires}}
		for permute in ([2]bool{false,true}) {
			nodes:[4]Topic
			for name,i in ([4]string{"a","b","c","d"}) {
				nodes[3-i if permute else i]={id=name,narration=name,visual_id=name,duration_ms=100}
			}
			for mask in 0..<16 {
				prior:[4]string
				n:=0
				for name,i in ([4]string{"a","b","c","d"}) {
					if mask & (1<<uint(i)) != 0 {prior[n]=name;n+=1}
				}
				want:[4]string
				count:=0
				if mask & 1 == 0 {
					if mask & 8 == 0 && mask & 6 != 6 {want[count]="d";count+=1}
					for name in ([2]string{left,right}) {
						if mask & (2 if name=="b" else 4) == 0 {want[count]=name;count+=1}
					}
					want[count]="a"
					count+=1
				}
				storage:[4]Step
				l,e:=plan({nodes[:],links[:]},"a",prior[:n],storage[:])
				if !testing.expect(t,e.code==.None && len(l.steps)==count && l.total_ms==100*i64(count)) {return}
				for j:=count-1;j>=0;j-=1 {
					for offset in ([3]i64{99,0,99}) {
						cue,local,ok:=cue_at(l,i64(j*100)+offset)
						testing.expect(t,ok && cue.topic.id==want[j] && local==offset && cue.start_ms==i64(j*100))
					}
				}
				for ms in ([2]i64{-1,l.total_ms}) {
					_,local,ok:=cue_at(l,ms)
					testing.expect(t,!ok && local==0)
				}
			}
		}
	}
}
