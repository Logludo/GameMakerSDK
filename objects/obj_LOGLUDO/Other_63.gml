/// @desc Async Dialog Handler (SceneLytics Dev Prompt)

var _id = ds_map_find_value(async_load, "id");

if (_id == auto_capture_dialog_id) {
	auto_capture_dialog_id = -1;
	
	// status is true if the developer pressed Okay, false if dismissed/cancelled
	if (ds_map_find_value(async_load, "status")) {
		var _raw = ds_map_find_value(async_load, "value");
		var _choice = 0;
		if (is_real(_raw)) {
			_choice = _raw;
		} else if (is_string(_raw) && _raw != "") {
			try {
				_choice = real(_raw);
			} catch(e) {
				_choice = 0;
			}
		}
		
		var _now = logludo_get_unix_time();
		if (_choice == 1) {
			// Option 1: "Run Scenelytics Capture"
			show_debug_message(">> LOGLUDO: Starting SceneLytics Capture sequence...");
			auto_capture_mode = true;
			auto_capture_original_room = room;
			auto_capture_timer = 0;
			room_goto(room_first);
		} else if (_choice == 3) {
			// Option 3: "Don't Remind for 1 week" (7 days = 604800 seconds)
			LOGLUDO.scenelytics_dev.dont_remind_until = _now + (7 * 86400);
			LOGLUDO.save_scenelytics_dev();
			show_debug_message(">> LOGLUDO: SceneLytics capture prompt suppressed for 1 week.");
		} else {
			// Option 2 ("No, Thanks") or anything else: skip for this session
			show_debug_message(">> LOGLUDO: SceneLytics capture skipped for this session.");
		}
	} else {
		show_debug_message(">> LOGLUDO: SceneLytics capture prompt cancelled.");
	}
}
