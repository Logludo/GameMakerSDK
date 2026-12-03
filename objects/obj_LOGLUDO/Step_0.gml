/// @desc Room Performance Pings, Path Sampling, Lifecycle Flush, & SceneLytics Hotkeys (F9 / F10)
if (object_get_name(object_index) != "obj_LOGLUDO" || (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled)) exit;
if (!variable_global_exists("logludo_sdk") || LOGLUDO._disabled) exit;

LOGLUDO._frame++;

// --- SceneLytics Manual Captures (DEV ONLY: RUN FROM IDE / DEBUG ONLY) ---
if (logludo_is_dev()) {
	// F10: Full Game Capture (DEV ONLY - Walks through all rooms sequentially)
	if (keyboard_check_pressed(vk_f10) || string_pos("recapture", string_lower(keyboard_string)) != 0) {
		keyboard_string = "";
		if (!auto_capture_mode && !auto_capture_restart_pending && capture_state == 0) {
			show_message("DEV ONLY: CAPTURING FULL GAME\n\nSceneLytics will now tour through all game rooms to capture level layouts.\nIf a room crashes, it will be skipped automatically on restart.\nClick OK to begin.");
			show_debug_message(">> --------------------------------------------------");
			show_debug_message(">> LOGLUDO: DEV ONLY: CAPTURING FULL GAME");
			show_debug_message(">> --------------------------------------------------");

			LOGLUDO.capture_queue.active = true;
			LOGLUDO.capture_queue.completed_rooms = [];
			LOGLUDO.capture_queue.skipped_rooms = [];
			LOGLUDO.capture_queue.attempting_room = room_get_name(room_first);
			LOGLUDO.save_capture_queue();

			auto_capture_mode = true;
			auto_capture_timer = 0;
			auto_capture_redirect_hops = 0;
			room_goto(room_first);
			exit;
		}
	}

	// F9: Single Room Capture (DEV ONLY - Captures the current active room)
	if (keyboard_check_pressed(vk_f9) || string_pos("capture", string_lower(keyboard_string)) != 0) {
		keyboard_string = "";
		if (capture_state == 0) {
			var _rname = room_get_name(room);
			show_message("DEV ONLY: CAPTURING CURRENT SCREENSHOT\n\nRoom: " + _rname + "\nClick OK to capture and upload this level image.");
			show_debug_message(">> --------------------------------------------------");
			show_debug_message(">> LOGLUDO: DEV ONLY: CAPTURING CURRENT SCREENSHOT (" + _rname + ")");
			show_debug_message(">> --------------------------------------------------");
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

	// F10 Room Initialization (when auto_capture_mode is active)
	if (auto_capture_mode) {
		if (auto_capture_redirect_hops > 30) {
			var _stuck_room = LOGLUDO.capture_queue.attempting_room;
			if (_stuck_room != "") {
				show_debug_message(">> LOGLUDO: Room '" + _stuck_room + "' exceeded redirect limit. Marking skipped...");
				LOGLUDO.mark_capture_room_skipped(_stuck_room);
			}
			if (capture_state > 0) {
				logludo_cleanup_capture_view(id);
				capture_state = 0;
			}
			auto_capture_timer = 3;
		} else {
			auto_capture_timer++;

			if (auto_capture_timer == 2 && capture_state == 0) {
				var _room_name = room_get_name(room);
				var _expected_room = LOGLUDO.capture_queue.attempting_room;
				if (_expected_room != "" && _expected_room != _room_name) {
					show_debug_message(">> LOGLUDO: Room '" + _expected_room + "' redirected to '" + _room_name + "' before capture. Marking skipped...");
					LOGLUDO.mark_capture_room_skipped(_expected_room);
				}

				if (LOGLUDO.is_capture_room_handled(_room_name)) {
					show_debug_message(">> LOGLUDO: Room '" + _room_name + "' already processed, advancing...");
					auto_capture_timer = 3;
				} else {
					LOGLUDO.capture_queue.attempting_room = _room_name;
					LOGLUDO.save_capture_queue();

					capture_room_name = _room_name;
					capture_tile_size = 3000;
					capture_cols = ceil(room_width / capture_tile_size);
					capture_rows = ceil(room_height / capture_tile_size);
					capture_tx = 0;
					capture_ty = 0;

					capture_prev_view_enabled = view_enabled;
					capture_prev_view_visible_0 = view_visible[0];
					capture_prev_view_visible_7 = view_visible[7];

					show_debug_message(">> LOGLUDO: Capturing room '" + _room_name + "' (" + string(capture_cols) + "x" + string(capture_rows) + " tiles)...");
					capture_state = 1;
				}
			}
		}
	}

	// Tile Capture State Machine (Executes for F9 single-room or F10 multi-room)
	if (capture_state == 1) {
		var _cx = capture_tx * capture_tile_size;
		var _cy = capture_ty * capture_tile_size;
		var _cw = min(capture_tile_size, room_width - _cx);
		var _ch = min(capture_tile_size, room_height - _cy);

		capture_surface = surface_create(_cw, _ch);
		view_enabled = true;
		if (!capture_prev_view_enabled) {
			view_visible[0] = true;
			view_surface_id[0] = -1;
		}
		view_visible[7] = true;
		if (view_camera[7] != -1) {
			camera_destroy(view_camera[7]);
			view_camera[7] = -1;
		}
		view_camera[7] = camera_create_view(_cx, _cy, _cw, _ch);
		view_surface_id[7] = capture_surface;

		capture_state = 2;
	} else if (capture_state == 2) {
		capture_state = 3;
	} else if (capture_state == 3) {
		if (auto_capture_mode && room_get_name(room) != capture_room_name) {
			logludo_cleanup_capture_view(id);
			if (capture_room_name != "") {
				LOGLUDO.mark_capture_room_skipped(capture_room_name);
			}
			capture_state = 0;
			auto_capture_timer = 3;
		} else {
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

			capture_tx++;
			if (capture_tx >= capture_cols) {
				capture_tx = 0;
				capture_ty++;
			}

			if (capture_ty >= capture_rows) {
				LOGLUDO.send_room_manifest(capture_room_name, room_width, room_height, capture_tile_size, capture_cols, capture_rows);
				logludo_cleanup_capture_view(id);

				if (auto_capture_mode) {
					LOGLUDO.mark_capture_room_completed(capture_room_name);
				}

				capture_state = 0;
				show_debug_message(">> LOGLUDO: Room '" + capture_room_name + "' capture complete!");
			} else {
				capture_state = 1;
			}
		}
	}

	// F10 Room Traversal & Advance
	if (auto_capture_mode) {
		if (capture_state == 0 && auto_capture_timer > 2) {
			auto_capture_timer = 0;
			auto_capture_redirect_hops = 0;
			var _next = LOGLUDO.get_next_uncaptured_room();
			if (_next != -1) {
				var _next_name = room_get_name(_next);
				show_debug_message(">> LOGLUDO: Advancing to next room: " + _next_name);
				LOGLUDO.capture_queue.attempting_room = _next_name;
				LOGLUDO.save_capture_queue();
				room_goto(_next);
			} else {
				auto_capture_mode = false;
				LOGLUDO.capture_queue.active = false;
				LOGLUDO.capture_queue.attempting_room = "";
				LOGLUDO.save_capture_queue();

				var _skipped_count = array_length(LOGLUDO.capture_queue.skipped_rooms);
				if (_skipped_count > 0) {
					show_debug_message(">> LOGLUDO: Capture tour finished! Captured " + string(array_length(LOGLUDO.capture_queue.completed_rooms)) + " room(s), skipped " + string(_skipped_count) + " crashed room(s): " + string(LOGLUDO.capture_queue.skipped_rooms));
				} else {
					show_debug_message(">> LOGLUDO: All rooms captured! Finalizing uploads...");
				}

				auto_capture_restart_pending = true;
				auto_capture_restart_timer = 0;
			}
		}
		exit;
	}

	// Pending restart after F10 uploads finish
	if (auto_capture_restart_pending) {
		auto_capture_restart_timer++;
		if (LOGLUDO.capture_active_requests <= 0 || auto_capture_restart_timer >= 180) {
			auto_capture_restart_pending = false;
			show_debug_message(">> LOGLUDO: SceneLytics full capture complete! Restarting game...");
			game_restart();
			exit;
		}
		exit;
	}
}

// 1. Safety fallback in case room changed without Other_4 firing
if (LOGLUDO._last_room_entered == -1) {
	LOGLUDO._last_room_entered = room;
}
if (current_tracked_room != room) {
	LOGLUDO._on_room_enter(id);
}

// 2. Room performance ping (after 10 seconds in room)
if (!room_ping_sent && (current_time - scene_enter_time_ms) >= 10000) {
	LOGLUDO.send_event("performance", {
		action: "ping",
		average_fps: round(fps_real),
		current_scene: current_scene_name
	});
	room_ping_sent = true;
}

// 3. Update Tracked Paths for Scenelytics (amortized array trimming)
if (variable_struct_names_count(LOGLUDO.tracked_paths) > 0) {
	var _keys = variable_struct_get_names(LOGLUDO.tracked_paths);
	var _len = array_length(_keys);
	for (var i = 0; i < _len; i++) {
		var _k = _keys[i];
		var _tracker = variable_struct_get(LOGLUDO.tracked_paths, _k);
		if (instance_exists(_tracker.inst)) {
			_tracker.dead_frames = 0;
			var _rx = round(_tracker.inst.x * 100) / 100;
			var _ry = round(_tracker.inst.y * 100) / 100;
			if (is_undefined(_tracker.last_x) || abs(_rx - _tracker.last_x) >= 0.75 || abs(_ry - _tracker.last_y) >= 0.75) {
				_tracker.last_x = _rx;
				_tracker.last_y = _ry;
				array_push(_tracker.path, [_rx, _ry]);
				var _plen = array_length(_tracker.path);
				if (_plen >= _tracker.max_len * 2) {
					array_delete(_tracker.path, 0, _plen - _tracker.max_len);
				}
			}
		} else {
			_tracker.dead_frames += 1;
			if (_tracker.dead_frames > 120) {
				variable_struct_remove(LOGLUDO.tracked_paths, _k);
			}
		}
	}
}

// 4. Application Lifecycle & Periodic Flush
// 2s in dev/run, 5s on HTML5/Web release, 60s on native release
var _flush_interval = logludo_is_dev() ? 2000 : (LOGLUDO.is_web ? 5000 : 60000);
if (current_time - LOGLUDO.last_flush_time >= _flush_interval) {
	if (array_length(LOGLUDO.event_buffer) > 0 && LOGLUDO.request_id == -1) {
		LOGLUDO.flush_events();
	}
}

var _paused = os_is_paused();
if (_paused && !was_paused) {
	if (array_length(LOGLUDO.event_buffer) > 0) {
		LOGLUDO.save_offline();
		LOGLUDO.flush_events();
	}
}
was_paused = _paused;
