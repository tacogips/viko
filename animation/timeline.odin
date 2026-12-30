package animation

// Milliseconds. Absolute sampling and playback share the same inclusive endpoint.
elapsed :: proc(now, start, duration: u64) -> u64 {
	return min(now-min(now,start),duration)
}

// Sample the clamped playhead as a fraction of the scene duration.
progress_at :: proc(now, duration: u64) -> f64 {
	if duration == 0 {return 0}
	return f64(elapsed(now, 0, duration)) / f64(duration)
}

Transport :: struct {
	now,duration: u64,
	running: bool,
}

Action :: enum {Play, Pause, Seek, Tick}

// specs/transport.qnt states these transitions for a duration of 10. Raven checks every state of
// that model, and tests/replay compares this procedure with its traces.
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
