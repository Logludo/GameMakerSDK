/// @desc Room Performance Pings

// --- Auto-Capture Sequence (DEV ONLY) ---
if (GM_build_type == "run") {
	if (string_pos("capture", string_lower(keyboard_string)) != 0) {
		keyboard_string = "";
		if (!auto_capture_mode) {
			auto_capture_mode = true;
			auto_capture_original_room = room;
			auto_capture_timer = 0;
			room_goto(room_first);
		}
	}
	
	if (auto_capture_mode) {
		auto_capture_timer++;
		
		// Wait 2 frames for drawing to stabilize in the new room
		if (auto_capture_timer == 2) {
			var _room_name = room_get_name(room);
			capture_room_name = _room_name;
			
			// Initialize tiling variables for auto-capture
			capture_tile_size = 3000;
			capture_cols = ceil(room_width / capture_tile_size);
			capture_rows = ceil(room_height / capture_tile_size);
			capture_tx = 0;
			capture_ty = 0;
			
			capture_state = 1; // Trigger the existing capture state machine
		}
		
		// When the capture state machine finishes, it resets capture_state to 0
		if (capture_state == 0 && auto_capture_timer > 2) {
			auto_capture_timer = 0;
			var _next = room_next(room);
			if (_next != -1) {
				room_goto(_next);
			} else {
				auto_capture_mode = false;
				room_goto(auto_capture_original_room);
			}
		}
		
		exit; // Skip the rest of the step event while in auto-capture mode
	}
}
// ----------------------------------------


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
	if (capture_state == 0) {
		if (GM_build_type == "run" && room_timer == game_get_speed(gamespeed_fps)) {
			var _room_name = room_get_name(room);
			if (!variable_struct_exists(captured_rooms, _room_name)) {
				variable_struct_set(captured_rooms, _room_name, true);
				capture_room_name = _room_name;
				
				// Initialize tiling variables
				capture_tile_size = 3000;
				capture_cols = ceil(room_width / capture_tile_size);
				capture_rows = ceil(room_height / capture_tile_size);
				capture_tx = 0;
				capture_ty = 0;
				
				capture_state = 1;
			}
		}
	} else if (capture_state == 1) {
		// Set up the camera for the current tile
		var _cx = capture_tx * capture_tile_size;
		var _cy = capture_ty * capture_tile_size;
		var _cw = min(capture_tile_size, room_width - _cx);
		var _ch = min(capture_tile_size, room_height - _cy);
		
		capture_surface = surface_create(_cw, _ch);
		view_enabled = true;
		view_visible[7] = true;
		view_camera[7] = camera_create_view(_cx, _cy, _cw, _ch);
		view_surface_id[7] = capture_surface;
		
		capture_state = 2; // Wait for draw
	} else if (capture_state == 2) {
		capture_state = 3; // Wait one more frame for pipeline to clear
	} else if (capture_state == 3) {
		var _fname = "logludo_temp_capture_" + string(capture_tx) + "_" + string(capture_ty) + ".png";
		if (surface_exists(capture_surface)) {
			surface_save(capture_surface, _fname);
			
			if (file_exists(_fname)) {
				var _buff = buffer_load(_fname);
				var _b64 = buffer_base64_encode(_buff, 0, buffer_get_size(_buff));
				buffer_delete(_buff);
				
				LOGLUDO.send_room_capture_tile(capture_room_name, _b64, capture_tx, capture_ty);
				file_delete(_fname);
			}
			surface_free(capture_surface);
		}
		
		// Move to next tile
		capture_tx++;
		if (capture_tx >= capture_cols) {
			capture_tx = 0;
			capture_ty++;
		}
		
		if (capture_ty >= capture_rows) {
			// Finished all tiles!
			LOGLUDO.send_room_manifest(capture_room_name, room_width, room_height, capture_tile_size, capture_cols, capture_rows);
			view_visible[7] = false;
			camera_destroy(view_camera[7]);
			capture_state = 0;
		} else {
			// Back to state 1 for the next tile
			capture_state = 1;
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

// 3. Update Tracked Paths for Scenelytics
if (variable_global_exists("logludo_sdk")) {
	var _keys = variable_struct_get_names(LOGLUDO.tracked_paths);
	var _len = array_length(_keys);
	for(var i = 0; i < _len; i++) {
		var _k = _keys[i];
		var _tracker = variable_struct_get(LOGLUDO.tracked_paths, _k);
		if (instance_exists(_tracker.inst)) {
			var _rx = round(_tracker.inst.x * 100) / 100;
			var _ry = round(_tracker.inst.y * 100) / 100;
			array_push(_tracker.path, [_rx, _ry]);
			if (array_length(_tracker.path) > _tracker.max_len) {
				array_delete(_tracker.path, 0, 1);
			}
		} else {
			variable_struct_remove(LOGLUDO.tracked_paths, _k);
		}
	}
}

// 4. Application Lifecycle & Timeout Threshold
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