/// @desc Room Performance Pings

// 1. Did the gentleman change rooms? If so, reset!
if (current_tracked_room != room) {
	current_tracked_room = room;
	room_timer = 0;
	room_ping_sent = false;
}

// 2. Only run the timer if we haven't pinged for this room yet, or if we need to capture
if (!room_ping_sent || (GM_build_type == "run" && !variable_struct_exists(captured_rooms, room_get_name(room)))) {
	room_timer++;
	
	// Dev Mode Capture: 1 second after room loads
	if (GM_build_type == "run" && room_timer == game_get_speed(gamespeed_fps)) {
		var _room_name = room_get_name(room);
		if (!variable_struct_exists(captured_rooms, _room_name)) {
			variable_struct_set(captured_rooms, _room_name, true);
			
			var _fname = "logludo_temp_capture_" + _room_name + ".png";
			screen_save(_fname);
			
			if (file_exists(_fname)) {
				var _buff = buffer_load(_fname);
				var _b64 = buffer_base64_encode(_buff, 0, buffer_get_size(_buff));
				buffer_delete(_buff);
				
				LOGLUDO.send_room_capture(_room_name, _b64);
				file_delete(_fname);
			}
		}
	}
	
	// 10 seconds (using the dynamic game speed so it scales properly)
	if (!room_ping_sent && room_timer >= (10 * game_get_speed(gamespeed_fps))) {
		// --- SEND PAYLOAD ---
		LOGLUDO.send_action("performance", "ping", {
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