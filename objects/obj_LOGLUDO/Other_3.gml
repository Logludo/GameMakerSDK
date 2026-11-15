/// @desc Session end

var _payload = {
	duration_seconds: round(current_time / 1000),
	exit_state: "normal_quit"
};

// Automatically bundle any in-memory aggregates (e.g. fruits_eaten_run) into session_end
var _aggs = LOGLUDO.aggregate_get_all(true);
var _agg_keys = variable_struct_get_names(_aggs);
for (var i = 0; i < array_length(_agg_keys); i++) {
	var _k = _agg_keys[i];
	variable_struct_set(_payload, _k, variable_struct_get(_aggs, _k));
}

LOGLUDO.send_event("session_end", _payload);

// Force the buffer to flush and save offline cache
LOGLUDO.save_offline();
LOGLUDO.flush_events();