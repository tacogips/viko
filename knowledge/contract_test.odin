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
