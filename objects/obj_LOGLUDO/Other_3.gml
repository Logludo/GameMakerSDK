/// @desc Session end

LOGLUDO.send_event("session_end", {
	duration_seconds: round(current_time / 1000),
	exit_state: "normal_quit"
});

// Force the buffer to flush before the game process gets annihilated
LOGLUDO.save_offline();
LOGLUDO.flush_events();