/// @desc Room Performance Pings & Dev Auto-Capture

// --- Auto-Capture Prompt & Sequence (DEV ONLY) ---
if (GM_build_type == "run") {
	// 1. Initial Prompt Check (runs once per game launch)
	if (!auto_capture_prompt_checked && !auto_capture_mode && !auto_capture_restart_pending) {
		auto_capture_prompt_checked = true;
		
		var _now = logludo_get_unix_time();
		var _has_captured = (LOGLUDO.scenelytics_dev.last_capture_time > 0);
		var _is_suppressed = (LOGLUDO.scenelytics_dev.dont_remind_until > _now);
		
		if (!_has_captured && !_is_suppressed) {
			show_debug_message(">> --------------------------------------------------");
			show_debug_message(">> LOGLUDO: SceneLytics dev capture prompt");
			show_debug_message(">> 1 = Run SceneLytics Capture");
			show_debug_message(">> 2 = Skip for this session");
			show_debug_message(">> 3 = Don't remind for 1 week");
			show_debug_message(">> --------------------------------------------------");
			var _msg = "SceneLytics Capture? 1 = Run, 2 = Skip, 3 = Snooze 1 week";
			auto_capture_dialog_id = get_integer_async(_msg, 1);
		}
	}
	
	// Manual trigger fallback: typing "recapture" (resets captured list and captures all rooms)
	if (string_pos("recapture", string_lower(keyboard_string)) != 0) {
		keyboard_string = "";
		LOGLUDO.scenelytics_dev.captured_rooms = [];
		LOGLUDO.scenelytics_dev.last_capture_time = 0;
		LOGLUDO.save_scenelytics_dev();
		show_debug_message(">> LOGLUDO: Cleared captured rooms! Starting fresh SceneLytics capture...");
		if (!auto_capture_mode && !auto_capture_restart_pending) {
			auto_capture_mode = true;
			auto_capture_original_room = room;
			auto_capture_timer = 0;
			room_goto(room_first);
			exit;
		}
	}

	// Manual trigger fallback: typing "capture"
	if (string_pos("capture", string_lower(keyboard_string)) != 0) {
		keyboard_string = "";
		if (!auto_capture_mode && !auto_capture_restart_pending) {
			auto_capture_mode = true;
			auto_capture_original_room = room;
			auto_capture_timer = 0;
			room_goto(room_first);
			exit;
		}
	}
	
	// 2. Auto-Capture Room Initialization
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
			
			// Save view settings to prevent blacking out
			capture_prev_view_enabled = view_enabled;
			capture_prev_view_visible_0 = view_visible[0];
			capture_prev_view_visible_7 = view_visible[7];
			
			// Track captured rooms
			var _already_captured = false;
			for (var i = 0; i < array_length(LOGLUDO.scenelytics_dev.captured_rooms); i++) {
				if (LOGLUDO.scenelytics_dev.captured_rooms[i] == _room_name) {
					_already_captured = true;
					break;
				}
			}
			if (!_already_captured) {
				array_push(LOGLUDO.scenelytics_dev.captured_rooms, _room_name);
			}
			
			show_debug_message(">> LOGLUDO: Capturing room '" + _room_name + "' (" + string(capture_cols) + "x" + string(capture_rows) + " tiles)...");
			capture_state = 1; // Trigger tile capture state machine
		}
	}
	
	// 2b. On-Demand Single-Room Auto-Capture (Navigating to any uncaptured level)
	if (!auto_capture_mode && !auto_capture_restart_pending && capture_state == 0) {
		if (room_timer >= 3 && !room_capture_checked) {
			room_capture_checked = true;
			var _rname = room_get_name(room);
			var _captured = false;
			for (var i = 0; i < array_length(LOGLUDO.scenelytics_dev.captured_rooms); i++) {
				if (LOGLUDO.scenelytics_dev.captured_rooms[i] == _rname) {
					_captured = true;
					break;
				}
			}
			if (!_captured) {
				show_debug_message(">> LOGLUDO: Detected uncaptured level '" + _rname + "'. Capturing level image in background...");
				array_push(LOGLUDO.scenelytics_dev.captured_rooms, _rname);
				LOGLUDO.save_scenelytics_dev();
				
				capture_room_name = _rname;
				capture_tile_size = 3000;
				capture_cols = ceil(room_width / capture_tile_size);
				capture_rows = ceil(room_height / capture_tile_size);
				capture_tx = 0;
				capture_ty = 0;
				capture_prev_view_enabled = view_enabled;
				capture_prev_view_visible_0 = view_visible[0];
				capture_prev_view_visible_7 = view_visible[7];
				capture_state = 1;
			}
		}
	}
	
	// 3. Tile Capture State Machine (must execute whenever capture_state > 0)
	if (capture_state == 1) {
		// Set up camera for current tile
		var _cx = capture_tx * capture_tile_size;
		var _cy = capture_ty * capture_tile_size;
		var _cw = min(capture_tile_size, room_width - _cx);
		var _ch = min(capture_tile_size, room_height - _cy);
		
		capture_surface = surface_create(_cw, _ch);
		view_enabled = true;
		// Keep view 0 visible if views were originally disabled so the screen doesn't go black during capture
		if (!capture_prev_view_enabled) {
			view_visible[0] = true;
			view_surface_id[0] = -1;
		}
		view_visible[7] = true;
		if (camera_exists(view_camera[7])) {
			camera_destroy(view_camera[7]);
		}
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
			view_surface_id[7] = -1;
			surface_free(capture_surface);
			capture_surface = -1;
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
			
			// Clean up view 7 and restore original view settings
			view_visible[7] = capture_prev_view_visible_7;
			view_surface_id[7] = -1;
			if (camera_exists(view_camera[7])) {
				camera_destroy(view_camera[7]);
			}
			view_camera[7] = -1;
			
			if (!capture_prev_view_enabled) {
				view_visible[0] = capture_prev_view_visible_0;
			}
			view_enabled = capture_prev_view_enabled;
			
			capture_state = 0;
			show_debug_message(">> LOGLUDO: Room '" + capture_room_name + "' capture complete!");
		} else {
			// Back to state 1 for the next tile
			capture_state = 1;
		}
	}
	
	// 4. Auto-Capture Room Traversal & Advance
	if (auto_capture_mode) {
		// When room capture finishes, capture_state returns to 0
		if (capture_state == 0 && auto_capture_timer > 2) {
			auto_capture_timer = 0;
			var _next = room_next(room);
			if (_next != -1) {
				show_debug_message(">> LOGLUDO: Advancing to next room: " + room_get_name(_next));
				room_goto(_next);
			} else {
				// Finished all rooms in the game!
				auto_capture_mode = false;
				LOGLUDO.scenelytics_dev.last_capture_time = logludo_get_unix_time();
				LOGLUDO.save_scenelytics_dev();
				show_debug_message(">> LOGLUDO: All rooms captured! Finalizing uploads...");
				
				auto_capture_restart_pending = true;
				auto_capture_restart_timer = 0;
			}
		}
		
		exit; // Skip gameplay logic while capturing
	}
	
	// 5. Pending restart after uploads finish
	if (auto_capture_restart_pending) {
		auto_capture_restart_timer++;
		// Wait until all upload requests complete, or timeout after 3 seconds (180 frames)
		if (LOGLUDO.capture_active_requests <= 0 || auto_capture_restart_timer >= 180) {
			auto_capture_restart_pending = false;
			show_debug_message(">> LOGLUDO: SceneLytics Capture complete! Restarting game...");
			game_restart();
			exit;
		}
		exit;
	}
}
// ----------------------------------------


// 1. Did the gentleman change rooms? If so, reset!
if (current_tracked_room != room) {
	current_tracked_room = room;
	room_timer = 0;
	room_ping_sent = false;
	room_capture_checked = false;
}
room_timer++;

// 2. Room performance ping (after 10 seconds)
if (!room_ping_sent) {
	
	// 10 seconds (using dynamic game speed so it scales properly)
	if (room_timer >= (10 * game_get_speed(gamespeed_fps))) {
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