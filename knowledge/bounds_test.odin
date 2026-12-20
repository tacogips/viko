#+test
package knowledge

import "core:mem"
import "core:testing"

@(test)
catalog_capacity :: proc(t:^testing.T) {
	oversized:[257]Topic
	_,bad:=lookup({oversized[:],nil},"a")
	testing.expect_value(t,bad.code,Code.LimitExceeded)
	links:[1025]Edge
	for &edge in links {edge={"a","b",.Requires}}
	aliases:[17]string
	for &key_name in aliases {key_name="same"}
	bytes:[257]u8
	for &b in bytes {b='a'}
	long:=string(bytes[:256])
	aliases[15]=long
	items:=[2]Topic{
		{id="a",narration="A",visual_id="a",duration_ms=1,aliases=aliases[:16]},
		{id="b",narration="B",visual_id="b",duration_ms=1},
	}
	storage:[2]Step
	l,e:=compile({items[:],links[:1024]},long,nil,storage[:])
	testing.expect(t,e.code==.None && len(l.steps)==2 && l.total_ms==2)
	_,e=compile({items[:],links[:]},long,nil,storage[:])
	testing.expect_value(t,e.code,Code.LimitExceeded)
	_,e=lookup({items[:],nil},string(bytes[:]))
	testing.expect_value(t,e.code,Code.LimitExceeded)
	items[0].aliases=aliases[:]
	_,e=lookup({items[:],nil},"a")
	testing.expect_value(t,e.code,Code.LimitExceeded)
	aliases[0]=string(bytes[:])
	items[0].aliases=aliases[:1]
	_,e=lookup({items[:],nil},"a")
	testing.expect_value(t,e.code,Code.LimitExceeded)
}

@(test)
two_hosts_without_allocations :: proc(t:^testing.T) {
	tracker:mem.Tracking_Allocator
	mem.tracking_allocator_init(&tracker,context.allocator)
	defer mem.tracking_allocator_destroy(&tracker)
	a,b:[6]Step
	valid:=false
	{
		context.allocator=mem.tracking_allocator(&tracker)
		context.temp_allocator=context.allocator
		first,e:=compile(math_catalog(),"正弦",nil,a[:])
		second,f:=compile(math_catalog(),"積分",nil,b[:])
		x,_,ok:=cue_at(first,2000)
		y,_,other:=cue_at(second,2500)
		valid=e.code==.None && f.code==.None && ok && other && x.topic.id=="sine" && y.topic.id=="integral"
	}
	testing.expect(t,valid)
	testing.expect_value(t,tracker.total_allocation_count,i64(0))
}

@(test)
oversized_references :: proc(t:^testing.T) {
	bytes:[257]u8
	for &b in bytes {b='a'}
	long:=string(bytes[:])
	c:=math_catalog()
	_,e:=plan(c,long,nil,nil)
	testing.expect_value(t,e.code,Code.LimitExceeded)
	known:=[1]string{long}
	_,e=compile(c,"unknown",known[:],nil)
	testing.expect_value(t,e.code,Code.LimitExceeded)
	edges:=[1]Edge{{"sine",long,.Requires}}
	_,e=plan({c.topics,edges[:]},"sine",nil,nil)
	testing.expect_value(t,e.code,Code.LimitExceeded)
}
