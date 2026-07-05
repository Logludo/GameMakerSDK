/// @desc Room Performance Pings

// 1. Did the gentleman change rooms? If so, reset!
if (current_tracked_room != room) {
	current_tracked_room = room;
	room_timer = 0;
	room_ping_sent = false;
}

// 2. Only run the timer if we haven't pinged for this room yet
if (!room_ping_sent) {
	room_timer++;
	
	// 10 seconds (using the dynamic game speed so it scales properly)
	if (room_timer >= (10 * game_get_speed(gamespeed_fps))) {
		// --- SEND PAYLOAD ---
		LOGLUDO.send_event("performance_ping", {
			average_fps: round(fps_real),
			current_scene: room_get_name(room)
		});
		room_ping_sent = true;
	}
}

// 3. Application Lifecycle & Timeout Threshold
if (variable_global_exists("logludo_sdk")) {
	// Timeout Threshold: 60 seconds (60000 ms)
	if (current_time - LOGLUDO.last_flush_time > 60000) {
		if (array_length(LOGLUDO.event_buffer) > 0 && LOGLUDO.request_id == -1) {
			LOGLUDO.flush_events();
		}
	}
	
	// Backgrounding (Lifecycle)
	if (os_is_paused()) {
		if (array_length(LOGLUDO.event_buffer) > 0 && LOGLUDO.request_id == -1) {
			LOGLUDO.save_offline();
			LOGLUDO.flush_events();
		}
	}
}