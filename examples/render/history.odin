package main

import k "../../knowledge"
import a "../../animation"
import "../../lesson"

history_frame :: proc(c:^a.Canvas,ms,duration:u64) -> bool {
	topics:=[4]k.Topic{
		{id="Enlightenment", formula="18th century"},
		{id="Estates-General", formula="5 May 1789"},
		{id="Assembly", formula="17 June 1789"},
		{id="Bastille", formula="14 July 1789"},
	}
	links:=[3]k.Edge{
		{"Enlightenment","Assembly",.Influences},
		{"Estates-General","Assembly",.Precedes},
		{"Assembly","Bastille",.Precedes},
	}
	return lesson.relations(c,{topics[:],links[:]},"France in 1789",ms,duration)
}
