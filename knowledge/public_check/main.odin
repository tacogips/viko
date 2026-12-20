package main
import k ".."
main :: proc() {
 public_seek_check()
 public_diamond_check()
 public_catalog_check()
 public_failure_check()
 cue, ok := k.demo("正弦")
 assert(ok && cue == "sine")
 storage: [16]k.Step
 lesson, issue := k.compile(k.math_catalog(), "sine", nil, storage[:])
 assert(issue.code == .None && len(lesson.steps) == 3)
}

public_catalog_check :: proc() {
 topics := [?]k.Topic{{id="root", narration="root", visual_id="root", duration_ms=10}}
 catalog := k.Catalog{topics[:], nil}
 storage: [1]k.Step
 lesson, issue := k.compile(catalog, "ROOT", nil, storage[:])
 assert(issue.code == .None && lesson.target == "root")
 step, local, ok := k.cue_at(lesson, 9)
 assert(ok && step.topic.visual_id == "root" && local == 9)
}

public_failure_check :: proc() {
 topics := [?]k.Topic{{id="root", narration="root", visual_id="root", duration_ms=10}}
 edges := [?]k.Edge{{"root", "missing", .Requires}}
 out := [?]k.Step{{topic=k.Topic{id="sentinel"}, start_ms=42}}
 lesson, issue := k.plan(k.Catalog{topics[:], edges[:]}, "root", nil, out[:])
 assert(issue.code == .MissingTopic && issue.id == "root" && issue.related == "missing" && issue.edge_index == 0)
 assert(len(lesson.steps) == 0 && out[0].topic.id == "sentinel" && out[0].start_ms == 42)
}

public_diamond_check :: proc() {
 topics := [?]k.Topic{{id="a",narration="a",visual_id="a",duration_ms=1},{id="b",narration="b",visual_id="b",duration_ms=1},{id="c",narration="c",visual_id="c",duration_ms=1},{id="d",narration="d",visual_id="d",duration_ms=1}}
 edges := [?]k.Edge{{"a","c",.Requires},{"a","b",.Requires},{"c","d",.Requires},{"c","d",.Requires},{"b","d",.Requires}}
 out: [4]k.Step
 lesson, issue := k.plan({topics[:],edges[:]},"a",nil,out[:])
 assert(issue.code == .None && len(lesson.steps)==4)
 assert(lesson.steps[0].topic.id=="d" && lesson.steps[1].topic.id=="c" && lesson.steps[2].topic.id=="b" && lesson.steps[3].topic.id=="a")
}

public_seek_check :: proc() {
 topics := [?]k.Topic{{id="end",narration="end",visual_id="end",duration_ms=7},{id="base",narration="base",visual_id="base",duration_ms=3}}
 edges := [?]k.Edge{{"end","base",.Requires}}
 out: [2]k.Step
 lesson, issue := k.compile({topics[:],edges[:]}, "end", nil, out[:])
 assert(issue.code == .None && lesson.total_ms == 10)
 step, offset, ok := k.cue_at(lesson, 3)
 assert(ok && step.topic.id == "end" && offset == 0)
 step, offset, ok = k.cue_at(lesson, 2)
 assert(ok && step.topic.id == "base" && offset == 2)
 step, offset, ok = k.cue_at(lesson, 9)
 assert(ok && step.topic.id == "end" && offset == 6)
 _, _, ok = k.cue_at(lesson, -1)
 assert(!ok)
 _, _, ok = k.cue_at(lesson, 10)
 assert(!ok)
}
