package animation

// Milliseconds. Absolute sampling and playback share the same inclusive endpoint.
elapsed :: proc(now, start, duration: u64) -> u64 {
	return min(now-min(now,start),duration)
}

Transport :: struct {
	now,duration: u64,
	running: bool,
}

Action :: enum {Play, Pause, Seek, Tick}

advance :: proc(t: Transport, action: Action, ms: u64 = 0) -> Transport {
	s := t
	s.now = min(s.now,s.duration)
	switch action {
	case .Play: s.running = true
	case .Pause: s.running = false
	case .Seek: s.now = min(ms,s.duration)
	case .Tick:
		if s.running {s.now += min(ms,s.duration-s.now)}
	}
	if s.now == s.duration {s.running = false}
	return s
}
