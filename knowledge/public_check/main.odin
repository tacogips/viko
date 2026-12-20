package main
import k ".."
main :: proc() {
 cue, ok := k.demo("正弦")
 assert(ok && cue == "sine")
 storage: [16]k.Step
 lesson, issue := k.compile(k.math_catalog(), "sine", nil, storage[:])
 assert(issue.code == .None && len(lesson.steps) == 3)
}
