/// @desc Session end
if (object_get_name(object_index) != "obj_LOGLUDO" || (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled)) exit;
if (!variable_global_exists("logludo_sdk") || LOGLUDO._disabled) exit;

// Emit final scene duration & exit telemetry before closing session
if (variable_instance_exists(id, "current_scene_name") && current_scene_name != "") {
	var _scene_elapsed_s = variable_instance_exists(id, "scene_enter_time_ms")
		? max(0, round((current_time - scene_enter_time_ms) / 100) / 10)
		: 0;
	LOGLUDO.send_event("gameplay", {
		action: "scene_exit",
		room_name: current_scene_name,
		scene_name: current_scene_name,
		next_scene: "",
		duration_seconds: _scene_elapsed_s,
		is_session_exit: true,
		exit_state: "normal_quit"
	});
}

var _payload = {
	duration_seconds: round(current_time / 1000),
	exit_state: "normal_quit",
	last_scene: variable_instance_exists(id, "current_scene_name") ? current_scene_name : (room_exists(room) ? room_get_name(room) : "unknown")
};

// Automatically bundle any in-memory aggregates into session_end
var _aggs = LOGLUDO.aggregate_get_all(true);
var _agg_keys = variable_struct_get_names(_aggs);
for (var i = 0; i < array_length(_agg_keys); i++) {
	var _k = _agg_keys[i];
	variable_struct_set(_payload, _k, variable_struct_get(_aggs, _k));
}

LOGLUDO.send_event("session_end", _payload);

// Force the buffer to flush and save offline cache
LOGLUDO.save_offline();
LOGLUDO.flush_events(true);
