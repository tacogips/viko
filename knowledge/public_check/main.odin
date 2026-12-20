package main
import k ".."
main :: proc() {
 public_catalog_check()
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
