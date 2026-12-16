/* ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ 
* LOGLUDO SDK by Logludo LLC
* ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ 
*/

#macro LOGLUDO global.logludo_sdk

global.logludo_settings = {
	api_url: "https://api.logludo.com/v0",
	game_ID: "__LOGLUDO_INJECT_GAME_ID_HERE__",
	capture_crashes: true,
	show_crash_dialog: undefined,
	capture_hotkeys_enabled: true,
	capture_require_modifier: true,
	capture_text_commands: false,
	controller_object: undefined,
	log_level: "info"
};

function logludo_is_dev() {
	return (GM_build_type == "run" || debug_mode);
}

function logludo_is_web() {
	return (os_browser != browser_not_a_browser || os_type == os_browser || os_type == os_gxgames);
}

function logludo_file_read_all(_filename) {
	if (!file_exists(_filename)) return "";
	var _f = file_text_open_read(_filename);
	if (_f < 0) return "";
	var _str = "";
	try {
		while (!file_text_eof(_f)) {
			_str += file_text_read_string(_f);
			file_text_readln(_f);
		}
	} catch (e) {}
	file_text_close(_f);
	return _str;
}

function logludo_file_write_all(_filename, _str) {
	var _f = file_text_open_write(_filename);
	if (_f < 0) return false;
	try {
		file_text_write_string(_f, _str);
	} catch (e) {
		file_text_close(_f);
		return false;
	}
	file_text_close(_f);
	return true;
}

function logludo_get_unix_time() {
	var _original_tz = date_get_timezone();
	date_set_timezone(timezone_utc);
	var _unix = floor(date_second_span(25569, date_current_datetime()));
	date_set_timezone(_original_tz);
	return _unix;
}

function logludo_fmt_coord(_val) {
	var _t = round(_val * 10);
	if (_t == 0) return "0";
	var _neg = (_t < 0);
	var _abs_t = abs(_t);
	var _whole = _abs_t div 10;
	var _frac = _abs_t mod 10;
	var _str = (_frac == 0) ? string(_whole) : (string(_whole) + "." + string(_frac));
	return _neg ? ("-" + _str) : _str;
}

function logludo_minify_path(_raw_path, _ax = 0, _ay = 0, _cur_x = undefined, _cur_y = undefined, _max_points = 0) {
	if (!is_array(_raw_path)) return "";
	var _raw_len = array_length(_raw_path);
	var _start_idx = (_max_points > 0 && _raw_len > _max_points) ? (_raw_len - _max_points) : 0;
	var _cap = (_raw_len - _start_idx) + 1;
	var _px_arr = array_create(_cap, 0);
	var _py_arr = array_create(_cap, 0);
	var _n = 0;
	var _last_x = 0;
	var _last_y = 0;

	// 1. Offset by anchor and deduplicate stationary points (< 0.75px movement)
	for (var _i = _start_idx; _i < _raw_len; _i++) {
		var _p = _raw_path[_i];
		if (!is_array(_p) || array_length(_p) < 2) continue;
		var _px = _p[0] - _ax;
		var _py = _p[1] - _ay;
		if (_n == 0 || abs(_px - _last_x) >= 0.75 || abs(_py - _last_y) >= 0.75) {
			_px_arr[_n] = _px;
			_py_arr[_n] = _py;
			_last_x = _px;
			_last_y = _py;
			_n++;
		}
	}

	// Ensure final event coordinate is included if it moved since the last sampled step
	if (!is_undefined(_cur_x) && !is_undefined(_cur_y)) {
		if (_n == 0 || abs(_cur_x - _last_x) >= 0.75 || abs(_cur_y - _last_y) >= 0.75) {
			_px_arr[_n] = _cur_x;
			_py_arr[_n] = _cur_y;
			_n++;
		}
	}

	if (_n < 2) return "";

	// 2. Simplify collinear/near-straight segments via iterative Ramer-Douglas-Peucker (1.5px tolerance)
	var _keep = array_create(_n, false);
	_keep[0] = true;
	_keep[_n - 1] = true;
	if (_n > 2) {
		var _stack = [[0, _n - 1]];
		var _eps_sq = 2.25;
		while (array_length(_stack) > 0) {
			var _seg = array_pop(_stack);
			var _i0 = _seg[0];
			var _i1 = _seg[1];
			if (_i1 - _i0 <= 1) continue;
			var _x0 = _px_arr[_i0];
			var _y0 = _py_arr[_i0];
			var _x1 = _px_arr[_i1];
			var _y1 = _py_arr[_i1];
			var _dx = _x1 - _x0;
			var _dy = _y1 - _y0;
			var _len_sq = _dx * _dx + _dy * _dy;
			var _max_d_sq = -1;
			var _max_idx = -1;
			for (var _j = _i0 + 1; _j < _i1; _j++) {
				var _qx = _px_arr[_j];
				var _qy = _py_arr[_j];
				var _d_sq;
				if (_len_sq <= 0.0001) {
					var _ox = _qx - _x0;
					var _oy = _qy - _y0;
					_d_sq = _ox * _ox + _oy * _oy;
				} else {
					var _t = ((_qx - _x0) * _dx + (_qy - _y0) * _dy) / _len_sq;
					if (_t < 0) _t = 0;
					else if (_t > 1) _t = 1;
					var _ox = _qx - (_x0 + _t * _dx);
					var _oy = _qy - (_y0 + _t * _dy);
					_d_sq = _ox * _ox + _oy * _oy;
				}
				if (_d_sq > _max_d_sq) {
					_max_d_sq = _d_sq;
					_max_idx = _j;
				}
			}
			if (_max_d_sq > _eps_sq && _max_idx != -1) {
				_keep[_max_idx] = true;
				array_push(_stack, [_i0, _max_idx]);
				array_push(_stack, [_max_idx, _i1]);
			}
		}
	}

	// 3. Encode compact coordinate string "x0,y0;x1,y1;..."
	var _out = "";
	for (var _k = 0; _k < _n; _k++) {
		if (_keep[_k]) {
			if (_out != "") _out += ";";
			_out += logludo_fmt_coord(_px_arr[_k]) + "," + logludo_fmt_coord(_py_arr[_k]);
		}
	}
	return _out;
}

function logludo_struct_copy(_src) {
	var _copy = {};
	if (!is_struct(_src)) return _copy;
	var _names = variable_struct_get_names(_src);
	for (var _i = 0; _i < array_length(_names); _i++) {
		var _k = _names[_i];
		variable_struct_set(_copy, _k, variable_struct_get(_src, _k));
	}
	return _copy;
}

function logludo_cleanup_capture_view(_inst) {
	if (variable_instance_exists(_inst, "capture_surface") && _inst.capture_surface != -1 && surface_exists(_inst.capture_surface)) {
		view_surface_id[7] = -1;
		surface_free(_inst.capture_surface);
		_inst.capture_surface = -1;
	}
	if (variable_instance_exists(_inst, "capture_prev_view_surface_7")) {
		view_surface_id[7] = _inst.capture_prev_view_surface_7;
	} else {
		view_surface_id[7] = -1;
	}
	if (variable_instance_exists(_inst, "capture_prev_view_visible_7")) {
		view_visible[7] = _inst.capture_prev_view_visible_7;
	}
	if (variable_instance_exists(_inst, "capture_camera") && _inst.capture_camera != -1) {
		if (variable_instance_exists(_inst, "capture_prev_view_camera_7")) {
			view_camera[7] = _inst.capture_prev_view_camera_7;
		} else {
			view_camera[7] = -1;
		}
		camera_destroy(_inst.capture_camera);
		_inst.capture_camera = -1;
	}
	if (variable_instance_exists(_inst, "capture_prev_view_enabled")) {
		if (!_inst.capture_prev_view_enabled && variable_instance_exists(_inst, "capture_prev_view_visible_0")) {
			view_visible[0] = _inst.capture_prev_view_visible_0;
		}
		view_enabled = _inst.capture_prev_view_enabled;
	}
}

LOGLUDO = {
	initialized: false,
	_disabled: false,
	_rename_warned: false,
	_controller_obj: -1,
	_controller_inst: noone,
	is_web: false,

	session_id: "",
	is_first_session_today: false,
	cached_domain: "",

	bucket: 1,
	days_since_install: 0,
	session_count: 0,
	active_mask: 0,
	first_open_date: 0,
	install_time: 0,
	completed_funnel_steps: [],
	completed_funnel_dropoffs: [],

	event_buffer: [],
	_buffer_raws: [],
	pending_batch: [],
	batch_limit: 10,
	request_id: -1,
	_flush_queued: false,
	_flush_queued_force: false,
	_flush_next_room_entry: false,
	auto_flush_on_room_entry: false,
	_last_room_entered: -1,
	_offline_dirty: false,

	capture_active_requests: 0,
	capture_request_ids: {},
	recent_event_history: [],
	dedup_window_ms: 2000,
	dedup_history_limit: 32,
	retry_after_time: 0,
	retry_backoff_ms: 0,

	_frame: 0,
	_spam_tracker: {},
	_path_call_tracker: {},
	_rate_warned_at: -99999,
	events_this_second: 0,
	last_event_second: 0,
	last_flush_time: 0,

	active_experiments: [],
	experiment_flags: {},
	experiment_request_id: -1,
	config_request_id: -1,
	configured_sample_rate: 1.0,
	session_sample_rate: 1.0,
	is_session_sampled: true,
	experiments_loaded: false,
	default_experiment_percentage: 50,
	_experiment_ready_callbacks: [],
	_experiment_warned: {},
	_exp_timeout_ts: -1,

	tracked_paths: {},
	active_links: {},
	_link_seq: 0,
	_aggregates: {},

	capture_queue: {
		game_id: "",
		active: false,
		attempting_room: "",
		completed_rooms: [],
		skipped_rooms: []
	},

	_game_id_warned: false,
	_dedup_warned_at: -99999,

	_get_setting: function(_key, _default = undefined) {
		if (!variable_global_exists("logludo_settings") || !is_struct(global.logludo_settings)) {
			return _default;
		}
		return variable_struct_exists(global.logludo_settings, _key)
			? variable_struct_get(global.logludo_settings, _key)
			: _default;
	},

	_is_game_id_configured: function() {
		var _gid = _get_setting("game_ID", "");
		return (is_string(_gid) && _gid != "" && string_pos("INJECT_GAME_ID", _gid) == 0);
	},

	_log_rank: function(_level) {
		switch (_level) {
			case "silent":  return 0;
			case "errors":  return 1;
			case "info":    return 2;
			case "verbose": return 3;
		}
		return 2;
	},

	_should_log: function(_level = "info") {
		var _cfg = _get_setting("log_level", "info");
		return (_log_rank(_cfg) >= _log_rank(_level));
	},

	_log: function(_level, _msg) {
		if (!logludo_is_dev() && _level != "errors") return;
		if (_should_log(_level)) {
			show_debug_message(_msg);
		}
	},

	configure: function(_options) {
		if (!is_struct(_options)) return;
		if (!variable_global_exists("logludo_settings") || !is_struct(global.logludo_settings)) {
			global.logludo_settings = {};
		}
		var _was_configured = _is_game_id_configured();
		var _keys = variable_struct_get_names(_options);
		for (var _i = 0; _i < array_length(_keys); _i++) {
			var _k = _keys[_i];
			variable_struct_set(global.logludo_settings, _k, variable_struct_get(_options, _k));
		}
		if (initialized && !_was_configured && _is_game_id_configured()) {
			_game_id_warned = false;
			save_device_data();
			_load_cached_config();
			_lock_session_sampling();
			fetch_config();
			fetch_experiments();
			if (array_length(event_buffer) > 0) {
				flush_events(false);
			}
		}
	},

	_resolve_controller_object: function() {
		var _custom = _get_setting("controller_object", undefined);
		if (!is_undefined(_custom) && _custom != -1 && object_exists(_custom)) {
			return _custom;
		}
		if (instance_exists(_controller_inst)) {
			return _controller_inst.object_index;
		}
		return asset_get_index("obj_LOGLUDO");
	},

	_is_controller_object: function(_obj_index) {
		var _expected = _resolve_controller_object();
		if (_expected != -1 && object_exists(_expected)) {
			return (_obj_index == _expected || object_is_ancestor(_obj_index, _expected));
		}
		return (object_get_name(_obj_index) == "obj_LOGLUDO");
	},

	_verify_controller: function() {
		if (_disabled) return false;
		var _obj = _resolve_controller_object();
		if (_obj == -1 || !object_exists(_obj)) {
			_disabled = true;
			if (!_rename_warned) {
				_rename_warned = true;
				_log("errors", ">> LOGLUDO ERROR: Controller object 'obj_LOGLUDO' was not found. Keep 'obj_LOGLUDO' in your project or set global.logludo_settings.controller_object.");
			}
			return false;
		}
		_controller_obj = _obj;
		return true;
	},

	_ensure_controller: function() {
		if (!_verify_controller()) return noone;
		if (!instance_exists(_controller_obj)) {
			_controller_inst = instance_create_depth(0, 0, 0, _controller_obj);
		} else if (!instance_exists(_controller_inst)) {
			_controller_inst = instance_find(_controller_obj, 0);
		}
		return _controller_inst;
	},

	is_experiments_ready: function() {
		if (!initialized) init();
		return experiments_loaded;
	},

	_hash_experiment_bucket: function(_name) {
		var _seed = string(bucket) + ":" + string(_name);
		var _hash = int64(0);
		var _len = string_length(_seed);
		for (var _i = 1; _i <= _len; _i++) {
			var _code = int64(ord(string_char_at(_seed, _i)));
			_hash = ((_hash * int64(31)) + _code) & int64($FFFFFFFF);
			if (_hash >= int64($80000000)) {
				_hash -= int64($100000000);
			}
		}
		return abs(_hash) mod 100;
	},

	_flush_experiment_callbacks: function() {
		if (_exp_timeout_ts != -1) {
			try { time_source_destroy(_exp_timeout_ts); } catch (e) {}
			_exp_timeout_ts = -1;
		}
		if (!is_array(_experiment_ready_callbacks) || array_length(_experiment_ready_callbacks) == 0) return;
		var _cbs = _experiment_ready_callbacks;
		_experiment_ready_callbacks = [];
		for (var i = 0; i < array_length(_cbs); i++) {
			var _cb = _cbs[i];
			if (is_callable(_cb)) {
				_cb();
			}
		}
	},

	when_experiments_ready: function(_callback, _timeout_ms = 500) {
		if (!is_callable(_callback)) return;
		if (!initialized) init();
		if (_disabled) return;
		if (experiments_loaded) {
			_callback();
			return;
		}
		array_push(_experiment_ready_callbacks, _callback);
		if (_timeout_ms > 0 && _exp_timeout_ts == -1) {
			_exp_timeout_ts = time_source_create(time_source_global, max(0.05, _timeout_ms / 1000), time_source_units_seconds, function() {
				if (variable_global_exists("logludo_sdk")) {
					LOGLUDO._flush_experiment_callbacks();
				}
			});
			time_source_start(_exp_timeout_ts);
		}
	},

	experiment: function(_name, _default_or_pct = undefined, _fallback_pct = undefined) {
		if (!initialized) init();
		if (is_struct(experiment_flags) && variable_struct_exists(experiment_flags, _name)) {
			return variable_struct_get(experiment_flags, _name);
		}
		for (var i = 0; i < array_length(active_experiments); i++) {
			if (active_experiments[i] == _name) return true;
		}

		var _explicit_default = is_bool(_default_or_pct) ? _default_or_pct : false;
		var _pct_to_use = undefined;
		if (!is_undefined(_fallback_pct) && is_numeric(_fallback_pct)) {
			_pct_to_use = clamp(_fallback_pct, 0, 100);
		} else if (!is_undefined(_default_or_pct) && !is_bool(_default_or_pct) && is_numeric(_default_or_pct)) {
			_pct_to_use = clamp(_default_or_pct, 0, 100);
		} else if (is_undefined(_default_or_pct)) {
			_pct_to_use = clamp(default_experiment_percentage, 0, 100);
		}

		if (!experiments_loaded && !is_undefined(_pct_to_use)) {
			var _bucket_val = _hash_experiment_bucket(_name);
			var _assigned = (_pct_to_use >= 100) ? true : ((_pct_to_use <= 0) ? false : (_bucket_val < _pct_to_use));

			if (!is_struct(experiment_flags)) experiment_flags = {};
			variable_struct_set(experiment_flags, _name, _assigned);
			if (_assigned && !_has_item(active_experiments, _name)) {
				array_push(active_experiments, _name);
			}

			if (logludo_is_dev()) {
				if (!is_struct(_experiment_warned) || !variable_struct_exists(_experiment_warned, _name)) {
					if (!is_struct(_experiment_warned)) _experiment_warned = {};
					variable_struct_set(_experiment_warned, _name, true);
					show_debug_message(">> LOGLUDO: experiment(\"" + string(_name) + "\") assigned locally at " + string(_pct_to_use) + "% default (" + (_assigned ? "experiment/true" : "control/false") + ") while awaiting server flags.");
				}
			}
			return _assigned;
		}

		if (!experiments_loaded && logludo_is_dev()) {
			if (!is_struct(_experiment_warned) || !variable_struct_exists(_experiment_warned, _name)) {
				if (!is_struct(_experiment_warned)) _experiment_warned = {};
				variable_struct_set(_experiment_warned, _name, true);
				show_debug_message(">> LOGLUDO WARNING: experiment(\"" + string(_name) + "\") called before server experiments loaded; returning default (" + string(_explicit_default) + ").");
			}
		}
		return _explicit_default;
	},

	_clamp_sample_rate: function(_rate) {
		var _n = real(_rate);
		if (is_nan(_n) || is_infinity(_n) || _n <= 0) return 1.0;
		if (_n > 1.0) return 1.0;
		return max(0.001, round(_n * 10000) / 10000);
	},

	_hash_session_to_unit: function(_sid) {
		var _h = 2166136261;
		var _s = string(_sid);
		var _len = string_length(_s);
		for (var _i = 1; _i <= _len; _i++) {
			var _c = ord(string_char_at(_s, _i));
			_h = ((_h ^ _c) * 16777619) & $FFFFFFFF;
		}
		return _h / 4294967296.0;
	},

	_lock_session_sampling: function() {
		session_sample_rate = configured_sample_rate;
		is_session_sampled = (session_sample_rate >= 1.0) || (_hash_session_to_unit(session_id) < session_sample_rate);
	},

	_load_cached_config: function() {
		var _str = logludo_file_read_all("logludo_config.json");
		if (_str == "") return;
		try {
			var _d = json_parse(_str);
			if (is_struct(_d) && variable_struct_exists(_d, "sample_rate")) {
				configured_sample_rate = _clamp_sample_rate(_d.sample_rate);
			}
		} catch (e) {}
	},

	_save_cached_config: function(_rate) {
		var _clamped = _clamp_sample_rate(_rate);
		configured_sample_rate = _clamped;
		logludo_file_write_all("logludo_config.json", json_stringify({ sample_rate: _clamped }));
	},

	fetch_config: function() {
		if (_disabled) return;
		if (global.logludo_settings.game_ID == "" || string_pos("INJECT_GAME_ID", global.logludo_settings.game_ID) > 0) return;
		var _url = global.logludo_settings.api_url + "/config?game_id=" + string(global.logludo_settings.game_ID);
		var _headers = ds_map_create();
		config_request_id = http_request(_url, "GET", _headers, "");
		ds_map_destroy(_headers);
	},

	fetch_experiments: function() {
		if (_disabled) return;
		if (global.logludo_settings.game_ID == "" || string_pos("INJECT_GAME_ID", global.logludo_settings.game_ID) > 0) {
			experiments_loaded = true;
			_flush_experiment_callbacks();
			return;
		}
		var _url = global.logludo_settings.api_url + "/experiments?game_id=" + string(global.logludo_settings.game_ID) + "&bucket=" + string(bucket);
		var _headers = ds_map_create();
		experiment_request_id = http_request(_url, "GET", _headers, "");
		ds_map_destroy(_headers);
		if (experiment_request_id == -1) {
			experiments_loaded = true;
			_flush_experiment_callbacks();
		}
	},

	_clone_experiment_flags: function() {
		var _copy = {};
		if (!is_struct(experiment_flags)) return _copy;
		var _names = variable_struct_get_names(experiment_flags);
		for (var i = 0; i < array_length(_names); i++) {
			var _k = _names[i];
			variable_struct_set(_copy, _k, variable_struct_get(experiment_flags, _k));
		}
		return _copy;
	},

	_attach_experiment_context: function(_payload) {
		if (!is_struct(_payload)) return;
		var _exp_len = array_length(active_experiments);
		if (_exp_len > 0 && !variable_struct_exists(_payload, "experiments")) {
			var _exp_copy = array_create(_exp_len);
			array_copy(_exp_copy, 0, active_experiments, 0, _exp_len);
			variable_struct_set(_payload, "experiments", _exp_copy);
		}
		if (is_struct(experiment_flags) && variable_struct_names_count(experiment_flags) > 0 && !variable_struct_exists(_payload, "experiment_flags")) {
			variable_struct_set(_payload, "experiment_flags", _clone_experiment_flags());
		}
	},

	track_path: function(_inst, _max_length = 60) {
		if (_disabled || !instance_exists(_inst)) return;
		var _key = string(_inst);
		if (variable_struct_exists(tracked_paths, _key)) {
			// Guard against accidental Step-event calls wiping the path every frame
			var _existing = variable_struct_get(tracked_paths, _key);
			_existing.max_len = _max_length;
			var _pt = variable_struct_exists(_path_call_tracker, _key) ? variable_struct_get(_path_call_tracker, _key) : undefined;
			if (is_struct(_pt)) {
				var _df = _frame - _pt.last_frame;
				if (_df >= 1 && _df <= 2) _pt.consec += 1;
				else if (_df > 2) _pt.consec = 1;
				_pt.last_frame = _frame;
				if (_pt.consec >= 4 && current_time - _pt.warned_at >= 10000) {
					_pt.warned_at = current_time;
					show_debug_message(">> LOGLUDO WARNING: LOGLUDO.track_path() is being called every frame (likely in a Step event). Call it once in Create instead.");
				}
			} else {
				variable_struct_set(_path_call_tracker, _key, { last_frame: _frame, consec: 1, warned_at: -99999 });
			}
			return;
		}
		variable_struct_set(tracked_paths, _key, {
			inst: _inst,
			path: [],
			max_len: max(2, _max_length),
			dead_frames: 0,
			last_x: undefined,
			last_y: undefined
		});
	},

	stop_tracking_path: function(_inst) {
		var _key = string(_inst);
		if (variable_struct_exists(tracked_paths, _key)) {
			variable_struct_remove(tracked_paths, _key);
		}
		if (variable_struct_exists(_path_call_tracker, _key)) {
			variable_struct_remove(_path_call_tracker, _key);
		}
	},

	start_link: function(_scope = "default") {
		_link_seq += 1;
		var _key = string(_scope);
		var _prefix = (_key == "" || _key == "default") ? "l" : _key;
		var _link_id = _prefix + "_" + string(_link_seq);
		variable_struct_set(active_links, _key, _link_id);
		return _link_id;
	},

	get_link: function(_scope = "default") {
		var _key = string(_scope);
		return variable_struct_exists(active_links, _key) ? variable_struct_get(active_links, _key) : undefined;
	},

	clear_link: function(_scope = "default") {
		var _key = string(_scope);
		if (variable_struct_exists(active_links, _key)) {
			variable_struct_remove(active_links, _key);
		}
	},

	_format_aggregate: function(_agg) {
		if (_agg.type == "sum") return _agg.value;
		if (_agg.type == "average") return (_agg.count > 0) ? (_agg.sum / _agg.count) : 0;
		if (_agg.type == "frequency") {
			var _keys = variable_struct_get_names(_agg.map);
			var _klen = array_length(_keys);
			var _arr = array_create(_klen);
			for (var i = 0; i < _klen; i++) {
				var _k = _keys[i];
				_arr[i] = { item: _k, count: variable_struct_get(_agg.map, _k) };
			}
			array_sort(_arr, function(a, b) { return b.count - a.count; });
			if (_klen > 10) array_resize(_arr, 10);
			return _arr;
		}
		return undefined;
	},

	aggregate_add: function(_name, _value, _type = "sum") {
		if (!variable_struct_exists(_aggregates, _name)) {
			var _init_struct = { type: _type };
			if (_type == "sum") _init_struct.value = 0;
			else if (_type == "average") { _init_struct.sum = 0; _init_struct.count = 0; }
			else if (_type == "frequency") _init_struct.map = {};
			variable_struct_set(_aggregates, _name, _init_struct);
		}

		var _agg = variable_struct_get(_aggregates, _name);
		if (_agg.type == "sum") {
			_agg.value += _value;
		} else if (_agg.type == "average") {
			_agg.sum += _value;
			_agg.count += 1;
		} else if (_agg.type == "frequency") {
			var _str_val = string(_value);
			var _cur = variable_struct_exists(_agg.map, _str_val) ? variable_struct_get(_agg.map, _str_val) : 0;
			variable_struct_set(_agg.map, _str_val, _cur + 1);
		}
	},

	aggregate_pop: function(_name) {
		if (!variable_struct_exists(_aggregates, _name)) return undefined;
		var _result = _format_aggregate(variable_struct_get(_aggregates, _name));
		variable_struct_remove(_aggregates, _name);
		return _result;
	},

	aggregate_get_all: function(_pop = false) {
		var _res = {};
		var _names = variable_struct_get_names(_aggregates);
		for (var i = 0; i < array_length(_names); i++) {
			var _k = _names[i];
			variable_struct_set(_res, _k, _format_aggregate(variable_struct_get(_aggregates, _k)));
		}
		if (_pop) {
			_aggregates = {};
		}
		return _res;
	},

	_has_item: function(_arr, _val) {
		if (!is_array(_arr)) return false;
		var _len = array_length(_arr);
		for (var i = 0; i < _len; i++) {
			if (_arr[i] == _val) return true;
		}
		return false;
	},

	save_device_data: function() {
		var _today_str = string(current_year) + "-" + string(current_month) + "-" + string(current_day);
		var _device_data = {
			game_id: global.logludo_settings.game_ID,
			bucket: bucket,
			install_time: install_time,
			session_count: session_count,
			active_mask: active_mask,
			first_open_date: first_open_date,
			last_session_date: _today_str,
			completed_funnel_steps: completed_funnel_steps,
			completed_funnel_dropoffs: completed_funnel_dropoffs
		};
		logludo_file_write_all("logludo_device.json", json_stringify(_device_data));
	},

	init: function() {
		if (initialized) return;
		if (!_verify_controller()) return;
		initialized = true;
		is_web = logludo_is_web();
		batch_limit = is_web ? 4 : 10;

		var _now = logludo_get_unix_time();
		session_id = "sess_" + string(_now) + "_" + string(get_timer());
		last_flush_time = current_time;
		recent_event_history = [];
		_buffer_raws = [];
		_spam_tracker = {};
		_path_call_tracker = {};
		retry_after_time = 0;
		retry_backoff_ms = 0;

		// 1. Load Unsent Log Events
		var _off_str = logludo_file_read_all("logludo_offline.json");
		if (_off_str != "") {
			try {
				var _saved = json_parse(_off_str);
				if (is_array(_saved)) {
					if (array_length(_saved) > 400) {
						array_delete(_saved, 0, array_length(_saved) - 400);
					}
					event_buffer = _saved;
					_buffer_raws = array_create(array_length(event_buffer), "");
					_offline_dirty = (array_length(event_buffer) > 0);
				}
			} catch (e) {}
		}

		// 2. Handle Device Identity & Cohorts
		install_time = _now;
		var _today_str = string(current_year) + "-" + string(current_month) + "-" + string(current_day);
		var _reset_device_data = false;

		var _dstr = logludo_file_read_all("logludo_device.json");
		if (_dstr != "") {
			try {
				var _device_data = json_parse(_dstr);
				if (variable_struct_exists(_device_data, "game_id") && _device_data.game_id != global.logludo_settings.game_ID) {
					_reset_device_data = true;
				} else {
					if (variable_struct_exists(_device_data, "bucket")) bucket = _device_data.bucket;
					if (variable_struct_exists(_device_data, "install_time")) install_time = _device_data.install_time;
					if (variable_struct_exists(_device_data, "session_count")) session_count = _device_data.session_count;
					if (variable_struct_exists(_device_data, "active_mask")) active_mask = _device_data.active_mask;
					if (variable_struct_exists(_device_data, "first_open_date")) first_open_date = _device_data.first_open_date;
					completed_funnel_steps = (variable_struct_exists(_device_data, "completed_funnel_steps") && is_array(_device_data.completed_funnel_steps))
						? _device_data.completed_funnel_steps : [];
					completed_funnel_dropoffs = (variable_struct_exists(_device_data, "completed_funnel_dropoffs") && is_array(_device_data.completed_funnel_dropoffs))
						? _device_data.completed_funnel_dropoffs : [];

					if (!is_real(first_open_date) || first_open_date < 1000000000) {
						first_open_date = _now;
					}

					var _last_session_date = variable_struct_exists(_device_data, "last_session_date") ? _device_data.last_session_date : "";
					if (_last_session_date != _today_str) {
						is_first_session_today = true;
					}
				}
			} catch (e) {
				_reset_device_data = true;
			}
		} else {
			_reset_device_data = true;
		}

		if (_reset_device_data) {
			bucket = irandom_range(1, 10);
			first_open_date = _now;
			session_count = 0;
			active_mask = 0;
			install_time = _now;
			is_first_session_today = true;
			completed_funnel_steps = [];
			completed_funnel_dropoffs = [];
		}

		session_count += 1;
		days_since_install = max(0, floor((_now - first_open_date) / 86400));

		if (days_since_install <= 30) {
			active_mask = active_mask | (1 << days_since_install);
		}

		save_device_data();

		// 3. Dev SceneLytics Capture Queue
		if (logludo_is_dev()) {
			load_capture_queue();
		}

		// 4. Load Cached Experiments & Fetch Latest Flags
		if (!_is_game_id_configured() && !_game_id_warned) {
			_game_id_warned = true;
			_log("errors", ">> LOGLUDO WARNING: game_ID is not configured. Set global.logludo_settings.game_ID or call LOGLUDO.configure({ game_ID: \"...\" }). Telemetry uploads are paused until configured.");
		}

		var _exp_str = logludo_file_read_all("logludo_experiments.json");
		if (_exp_str != "") {
			try {
				var _saved_exp = json_parse(_exp_str);
				if (is_struct(_saved_exp)) {
					if (variable_struct_exists(_saved_exp, "experiments") && is_array(_saved_exp.experiments)) {
						active_experiments = _saved_exp.experiments;
					}
					if (variable_struct_exists(_saved_exp, "flags") && is_struct(_saved_exp.flags)) {
						experiment_flags = _saved_exp.flags;
					}
					experiments_loaded = true;
				}
			} catch (e) {}
		}
		_load_cached_config();
		_lock_session_sampling();
		fetch_config();
		fetch_experiments();
	},

	load_capture_queue: function() {
		var _str = logludo_file_read_all("logludo_capture_queue.json");
		if (_str != "") {
			try {
				var _data = json_parse(_str);
				if (is_struct(_data) && variable_struct_exists(_data, "game_id") && _data.game_id == global.logludo_settings.game_ID) {
					capture_queue.game_id = _data.game_id;
					capture_queue.active = variable_struct_exists(_data, "active") ? bool(_data.active) : false;
					capture_queue.attempting_room = variable_struct_exists(_data, "attempting_room") ? string(_data.attempting_room) : "";
					capture_queue.completed_rooms = (variable_struct_exists(_data, "completed_rooms") && is_array(_data.completed_rooms)) ? _data.completed_rooms : [];
					capture_queue.skipped_rooms = (variable_struct_exists(_data, "skipped_rooms") && is_array(_data.skipped_rooms)) ? _data.skipped_rooms : [];
					return;
				}
			} catch (e) {}
		}
		capture_queue.game_id = global.logludo_settings.game_ID;
		capture_queue.active = false;
		capture_queue.attempting_room = "";
		capture_queue.completed_rooms = [];
		capture_queue.skipped_rooms = [];
	},

	save_capture_queue: function() {
		capture_queue.game_id = global.logludo_settings.game_ID;
		logludo_file_write_all("logludo_capture_queue.json", json_stringify(capture_queue));
	},

	mark_capture_room_completed: function(_room_name) {
		if (!_has_item(capture_queue.completed_rooms, _room_name)) {
			array_push(capture_queue.completed_rooms, _room_name);
		}
		if (capture_queue.attempting_room == _room_name) {
			capture_queue.attempting_room = "";
		}
		save_capture_queue();
	},

	mark_capture_room_skipped: function(_room_name) {
		if (_room_name != "" && !_has_item(capture_queue.completed_rooms, _room_name) && !_has_item(capture_queue.skipped_rooms, _room_name)) {
			array_push(capture_queue.skipped_rooms, _room_name);
		}
		if (capture_queue.attempting_room == _room_name) {
			capture_queue.attempting_room = "";
		}
		save_capture_queue();
	},

	is_capture_room_handled: function(_room_name) {
		return (_has_item(capture_queue.completed_rooms, _room_name) || _has_item(capture_queue.skipped_rooms, _room_name));
	},

	get_next_uncaptured_room: function() {
		var _r = room_first;
		var _guard = 0;
		while (_r != -1 && _guard < 10000) {
			if (!is_capture_room_handled(room_get_name(_r))) {
				return _r;
			}
			_r = room_next(_r);
			_guard++;
		}
		return -1;
	},

	save_offline: function() {
		if (!_offline_dirty) return;
		if (logludo_file_write_all("logludo_offline.json", json_stringify(event_buffer))) {
			_offline_dirty = false;
		}
	},

	_on_room_enter: function(_ctrl) {
		if (_disabled) return;
		_last_room_entered = room;

		if (_ctrl.current_tracked_room != room) {
			var _prev_scene = variable_instance_exists(_ctrl, "current_scene_name") ? _ctrl.current_scene_name : "";
			var _scene_elapsed_s = variable_instance_exists(_ctrl, "scene_enter_time_ms")
				? max(0, round((current_time - _ctrl.scene_enter_time_ms) / 100) / 10)
				: 0;
			if (_prev_scene != "" && _scene_elapsed_s >= 0.2) {
				send_event("gameplay", {
					action: "scene_exit",
					room_name: _prev_scene,
					scene_name: _prev_scene,
					next_scene: room_exists(room) ? room_get_name(room) : "unknown",
					duration_seconds: _scene_elapsed_s,
					is_session_exit: false
				});
			}

			_ctrl.current_tracked_room = room;
			_ctrl.current_scene_name = room_exists(room) ? room_get_name(room) : "unknown";
			_ctrl.scene_enter_time_ms = current_time;
			_ctrl.room_ping_sent = false;
			active_links = {};

			if (variable_struct_names_count(tracked_paths) > 0) {
				var _tkeys = variable_struct_get_names(tracked_paths);
				for (var _ti = 0; _ti < array_length(_tkeys); _ti++) {
					var _tk = _tkeys[_ti];
					var _tr = variable_struct_get(tracked_paths, _tk);
					if (!instance_exists(_tr.inst)) {
						variable_struct_remove(tracked_paths, _tk);
					}
				}
			}
		}

		if (_flush_next_room_entry || auto_flush_on_room_entry) {
			_flush_next_room_entry = false;
			flush_events(false);
		}
	},

	/// @desc Flush buffered events on room entry. Call with no arguments in Room Creation Code for a one-shot flush on entry, or pass true/false to enable/disable globally.
	flush_on_room_entry: function(_auto_enable = undefined) {
		if (!initialized) init();
		if (_disabled) return;
		var _ctrl = _ensure_controller();
		if (_ctrl == noone) return;

		if (is_bool(_auto_enable)) {
			auto_flush_on_room_entry = _auto_enable;
			if (!_auto_enable) {
				_flush_next_room_entry = false;
				return;
			}
		}

		// If Other_4 already ran for this room, flush immediately; otherwise defer to Other_4 so scene_exit and Room Creation Code events batch together.
		if (_last_room_entered == room && _ctrl.current_tracked_room == room) {
			flush_events(false);
		} else {
			_flush_next_room_entry = true;
		}
	},

	/// @desc Shorthand to flush queued events immediately (queues follow-up flush if an HTTP request is already in flight).
	flush: function(_force = false) {
		if (!initialized) init();
		if (_disabled) return;
		_ensure_controller();
		flush_events(_force);
	},

	funnel_step: function(_step_id, _payload = {}) {
		if (!initialized) init();
		if (_disabled || is_undefined(_step_id)) return;
		var _step_key = string_lower(string(_step_id));
		if (_step_key == "") return;

		if (_has_item(completed_funnel_steps, _step_key)) {
			return;
		}

		var _prior = array_create(array_length(completed_funnel_steps));
		array_copy(_prior, 0, completed_funnel_steps, 0, array_length(completed_funnel_steps));
		array_push(completed_funnel_steps, _step_key);
		save_device_data();

		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "action", "funnel_step");
		variable_struct_set(_payload, "step_id", _step_id);
		variable_struct_set(_payload, "step_name", _step_id);
		variable_struct_set(_payload, "funnel_once", true);
		if (!variable_struct_exists(_payload, "prior_steps")) {
			variable_struct_set(_payload, "prior_steps", _prior);
		}
		send_event("progression", _payload);
	},

	funnel_dropoff: function(_step_id, _reason = "abandoned", _payload = {}) {
		if (!initialized) init();
		if (_disabled || is_undefined(_step_id)) return;
		var _step_key = string_lower(string(_step_id));
		if (_step_key == "") return;

		if (_has_item(completed_funnel_steps, _step_key) || _has_item(completed_funnel_dropoffs, _step_key)) {
			return;
		}
		array_push(completed_funnel_dropoffs, _step_key);
		save_device_data();

		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "action", "dropoff");
		variable_struct_set(_payload, "step_id", _step_id);
		variable_struct_set(_payload, "step_name", _step_id);
		variable_struct_set(_payload, "dropoff_reason", _reason);
		variable_struct_set(_payload, "funnel_once", true);
		send_event("progression", _payload);
	},

	_purge_unflushed_spam: function(_name, _action_str) {
		var _locked = (request_id != -1) ? array_length(pending_batch) : 0;
		for (var _i = array_length(event_buffer) - 1; _i >= _locked; _i--) {
			var _ev = event_buffer[_i];
			if (_ev.event_name == _name) {
				var _ev_act = (is_struct(_ev.payload) && variable_struct_exists(_ev.payload, "action")) ? string(_ev.payload.action) : "";
				if (_ev_act == _action_str) {
					array_delete(event_buffer, _i, 1);
					if (_i < array_length(_buffer_raws)) {
						array_delete(_buffer_raws, _i, 1);
					}
					_offline_dirty = true;
				}
			}
		}
	},

	_check_step_spam: function(_name, _action_str, _is_exempt) {
		if (_is_exempt) return false;

		if (variable_struct_names_count(_spam_tracker) > 64) {
			var _skeys = variable_struct_get_names(_spam_tracker);
			for (var _si = 0; _si < array_length(_skeys); _si++) {
				var _sk = _skeys[_si];
				var _srec = variable_struct_get(_spam_tracker, _sk);
				if (current_time - _srec.win_start > 10000 && current_time >= _srec.blocked_until) {
					variable_struct_remove(_spam_tracker, _sk);
				}
			}
		}

		var _sig = string(_name) + "|" + _action_str;
		var _rec;
		if (variable_struct_exists(_spam_tracker, _sig)) {
			_rec = variable_struct_get(_spam_tracker, _sig);
			var _df = _frame - _rec.last_frame;
			if (_df >= 1 && _df <= 2) {
				_rec.consec_frames += 1;
			} else if (_df > 2) {
				_rec.consec_frames = 1;
			}
			_rec.last_frame = _frame;

			if (current_time - _rec.win_start >= 1000) {
				_rec.win_start = current_time;
				_rec.win_count = 1;
			} else {
				_rec.win_count += 1;
			}
		} else {
			_rec = {
				last_frame: _frame,
				consec_frames: 1,
				win_start: current_time,
				win_count: 1,
				warned_at: -99999,
				blocked_until: 0
			};
			variable_struct_set(_spam_tracker, _sig, _rec);
		}

		var _is_loop_spam = (_rec.consec_frames >= 4) || (_rec.win_count > 12 && _rec.consec_frames >= 3) || (current_time < _rec.blocked_until);
		if (_is_loop_spam) {
			_rec.blocked_until = current_time + 2000;
			_purge_unflushed_spam(_name, _action_str);
			if (current_time - _rec.warned_at >= 10000) {
				_rec.warned_at = current_time;
				var _label = (_action_str != "") ? (_name + " / " + _action_str) : _name;
				show_debug_message(">> LOGLUDO WARNING: Event '" + _label + "' is being called repeatedly every frame (likely in a Step event). Blocked to prevent spam & wasted quota. Move it out of Step or use LOGLUDO.aggregate_add().");
			}
			return true;
		}
		return false;
	},

	send_event: function(_name, _payload = {}) {
		if (!initialized) init();
		if (_disabled) return;

		var _is_critical_unsampled = (_name == "error" || _name == "monetization");
		if (!_is_critical_unsampled && !is_session_sampled) {
			return;
		}

		// Clone caller struct (and nested scenelytics struct) so normalization never mutates caller data
		_payload = is_struct(_payload) ? logludo_struct_copy(_payload) : {};
		if (variable_struct_exists(_payload, "scenelytics") && is_struct(_payload.scenelytics)) {
			variable_struct_set(_payload, "scenelytics", logludo_struct_copy(_payload.scenelytics));
		}

		var _action_str = variable_struct_exists(_payload, "action") ? string(_payload.action) : "";
		var _is_funnel = (variable_struct_exists(_payload, "funnel_once") && _payload.funnel_once);
		var _is_lifecycle = (_name == "session_start" || _name == "session_end");
		var _is_critical = (_is_lifecycle || _name == "error" || _name == "monetization" || _is_funnel);

		// 1. Step-event / per-signature loop spam guard (catches both identical and changing payloads in Step events)
		if (_check_step_spam(_name, _action_str, _is_lifecycle || _is_funnel)) {
			return;
		}

		// 2. Global rate limiting: max 20 events/sec for non-critical events
		var _current_sec = current_time div 1000;
		if (_current_sec != last_event_second) {
			last_event_second = _current_sec;
			events_this_second = 0;
		}
		events_this_second++;
		if (events_this_second > 20 && !_is_critical) {
			if (current_time - _rate_warned_at >= 5000) {
				_rate_warned_at = current_time;
				show_debug_message(">> LOGLUDO WARNING: Event rate limit (>20/sec) exceeded while logging '" + string(_name) + "'. Dropping excess events.");
			}
			return;
		}
		if (array_length(event_buffer) >= (_is_critical ? 400 : 150)) return;

		// 3. Spatial data extraction
		var _track_to_extract = undefined;
		if (variable_struct_exists(_payload, "track_id")) {
			_track_to_extract = variable_struct_get(_payload, "track_id");
		} else if (variable_struct_exists(_payload, "scenelytics")) {
			var _scene_obj = variable_struct_get(_payload, "scenelytics");
			if (is_struct(_scene_obj) && variable_struct_exists(_scene_obj, "track_id")) {
				_track_to_extract = variable_struct_get(_scene_obj, "track_id");
			}
		}

		var _has_coords = (variable_struct_exists(_payload, "x") || variable_struct_exists(_payload, "y") || variable_struct_exists(_payload, "endX") || variable_struct_exists(_payload, "endY") || (!is_undefined(_track_to_extract) && (instance_exists(_track_to_extract) || variable_struct_exists(tracked_paths, string(_track_to_extract)))));
		if (_has_coords && !variable_struct_exists(_payload, "scenelytics")) {
			variable_struct_set(_payload, "scenelytics", {});
		}

		var _ax = (instance_exists(_controller_inst)) ? _controller_inst.x : 0;
		var _ay = (instance_exists(_controller_inst)) ? _controller_inst.y : 0;

		if (variable_struct_exists(_payload, "scenelytics")) {
			var _scene = variable_struct_get(_payload, "scenelytics");

			if (variable_struct_exists(_payload, "x")) { _scene.x = _payload.x; variable_struct_remove(_payload, "x"); }
			if (variable_struct_exists(_payload, "y")) { _scene.y = _payload.y; variable_struct_remove(_payload, "y"); }
			if (variable_struct_exists(_payload, "endX")) { _scene.endX = _payload.endX; variable_struct_remove(_payload, "endX"); }
			if (variable_struct_exists(_payload, "endY")) { _scene.endY = _payload.endY; variable_struct_remove(_payload, "endY"); }
			if (variable_struct_exists(_payload, "link_id")) { _scene.link_id = _payload.link_id; variable_struct_remove(_payload, "link_id"); }
			if (variable_struct_exists(_payload, "link_scope")) {
				if (!variable_struct_exists(_scene, "link_scope")) _scene.link_scope = _payload.link_scope;
				variable_struct_remove(_payload, "link_scope");
			}

			if (variable_struct_exists(_scene, "link_scope")) {
				var _resolved_link = get_link(_scene.link_scope);
				if (!is_undefined(_resolved_link) && !variable_struct_exists(_scene, "link_id")) {
					_scene.link_id = _resolved_link;
				}
				variable_struct_remove(_scene, "link_scope");
			}

			if (variable_struct_exists(_scene, "link_id")) {
				if (is_undefined(_scene.link_id) || string(_scene.link_id) == "") {
					variable_struct_remove(_scene, "link_id");
				} else {
					_scene.link_id = string(_scene.link_id);
				}
			}

			if (!is_undefined(_track_to_extract)) {
				if (instance_exists(_track_to_extract)) {
					if (!variable_struct_exists(_scene, "x")) _scene.x = _track_to_extract.x;
					if (!variable_struct_exists(_scene, "y")) _scene.y = _track_to_extract.y;
				} else {
					var _tstr = string(_track_to_extract);
					if (variable_struct_exists(tracked_paths, _tstr)) {
						var _tr = variable_struct_get(tracked_paths, _tstr);
						var _tr_len = array_length(_tr.path);
						if (_tr_len > 0) {
							if (!variable_struct_exists(_scene, "x")) _scene.x = _tr.path[_tr_len - 1][0];
							if (!variable_struct_exists(_scene, "y")) _scene.y = _tr.path[_tr_len - 1][1];
						}
					}
				}
			}

			if (variable_struct_exists(_scene, "x")) _scene.x = round((_scene.x - _ax) * 100) / 100;
			if (variable_struct_exists(_scene, "y")) _scene.y = round((_scene.y - _ay) * 100) / 100;
			if (variable_struct_exists(_scene, "endX")) _scene.endX = round((_scene.endX - _ax) * 100) / 100;
			if (variable_struct_exists(_scene, "endY")) _scene.endY = round((_scene.endY - _ay) * 100) / 100;

			if (!variable_struct_exists(_payload, "room_name")) {
				variable_struct_set(_payload, "room_name", room_exists(room) ? room_get_name(room) : "unknown");
			}
		}

		variable_struct_set(_payload, "build_type", logludo_is_dev() ? "run" : "build");

		if (os_browser != browser_not_a_browser) {
			if (cached_domain == "") {
				try {
					var _dom = url_get_domain();
					if (is_string(_dom) && _dom != "") {
						cached_domain = _dom;
					}
				} catch (e) {}
			}
			if (cached_domain != "" && !variable_struct_exists(_payload, "domain")) {
				variable_struct_set(_payload, "domain", cached_domain);
			}
		}

		_attach_experiment_context(_payload);

		// 4. Canonical deduplication BEFORE attaching volatile recent_path breadcrumbs
		var _dedup_str = json_stringify(_payload);
		var _buf_len = array_length(event_buffer);
		var _raw_len = array_length(_buffer_raws);
		var _check_start = max(0, min(_buf_len, _raw_len) - 20);
		for (var i = min(_buf_len, _raw_len) - 1; i >= _check_start; i--) {
			if (_buffer_raws[i] == _dedup_str && event_buffer[i].event_name == _name) {
				return;
			}
		}

		var _dedup_key = _name + "|" + _dedup_str;
		var _hist_len = array_length(recent_event_history);
		for (var i = _hist_len - 1; i >= 0; i--) {
			var _entry = recent_event_history[i];
			if (current_time - _entry.time >= dedup_window_ms) {
				array_delete(recent_event_history, i, 1);
			} else if (_entry.key == _dedup_key) {
				_entry.time = current_time;
				if (logludo_is_dev() && current_time - _dedup_warned_at >= 2000) {
					_dedup_warned_at = current_time;
					_log("info", ">> LOGLUDO: Suppressed duplicate event '" + string(_name) + "' within " + string(dedup_window_ms) + "ms dedup window.");
				}
				return;
			}
		}

		array_push(recent_event_history, { key: _dedup_key, time: current_time });
		if (array_length(recent_event_history) > dedup_history_limit) {
			array_delete(recent_event_history, 0, 1);
		}

		// 5. Attach minified recent movement path only after deduplication passes
		if (variable_struct_exists(_payload, "scenelytics") && !is_undefined(_track_to_extract)) {
			var _scene = variable_struct_get(_payload, "scenelytics");
			var _inst_str = string(_track_to_extract);
			if (is_struct(_scene) && variable_struct_exists(tracked_paths, _inst_str)) {
				var _tracker = variable_struct_get(tracked_paths, _inst_str);
				var _cur_x = variable_struct_exists(_scene, "x") ? _scene.x : undefined;
				var _cur_y = variable_struct_exists(_scene, "y") ? _scene.y : undefined;
				var _minified = logludo_minify_path(_tracker.path, _ax, _ay, _cur_x, _cur_y, _tracker.max_len);
				if (_minified != "") {
					variable_struct_set(_scene, "recent_path", _minified);
				}
			}
		}

		array_push(event_buffer, {
			game_id:      global.logludo_settings.game_ID,
			game_version: GM_version,
			session_id:   session_id,
			event_name:   _name,
			sample_rate:  _is_critical_unsampled ? 1.0 : session_sample_rate,
			payload:      _payload
		});
		array_push(_buffer_raws, _dedup_str);
		_offline_dirty = true;

		var _flush_now = logludo_is_dev() || (is_web && _is_critical) || (array_length(event_buffer) >= batch_limit);
		if (_flush_now && request_id == -1 && current_time >= retry_after_time) {
			flush_events();
		}
	},

	flush_events: function(_force = false) {
		if (_disabled) return;
		if (!_is_game_id_configured()) {
			if (!_game_id_warned) {
				_game_id_warned = true;
				_log("errors", ">> LOGLUDO WARNING: Skipping flush because game_ID is not configured.");
			}
			return;
		}
		var _total = array_length(event_buffer);
		if (_total == 0) return;
		if (request_id != -1) {
			_flush_queued = true;
			if (_force) _flush_queued_force = true;
			return;
		}
		if (!_force && current_time < retry_after_time) return;

		_flush_queued = false;
		_flush_queued_force = false;
		last_flush_time = current_time;

		var _count = min(_total, 50);
		pending_batch = array_create(_count);
		array_copy(pending_batch, 0, event_buffer, 0, _count);

		var _json = json_stringify(pending_batch);
		_log("verbose", ">> LOGLUDO PACKET OUTBOUND: " + _json);

		var _headers = ds_map_create();
		ds_map_add(_headers, "Content-Type", "application/json");
		request_id = http_request(global.logludo_settings.api_url, "POST", _headers, _json);
		ds_map_destroy(_headers);
		if (request_id == -1) {
			mark_flush_failed();
		}
	},

	mark_flush_failed: function() {
		pending_batch = [];
		request_id = -1;
		retry_backoff_ms = (retry_backoff_ms <= 0) ? 2000 : min(retry_backoff_ms * 2, 30000);
		retry_after_time = current_time + retry_backoff_ms;
	},

	clear_pending: function() {
		var _del_count = min(array_length(pending_batch), array_length(event_buffer));
		if (_del_count > 0) {
			array_delete(event_buffer, 0, _del_count);
			var _raw_del = min(_del_count, array_length(_buffer_raws));
			if (_raw_del > 0) {
				array_delete(_buffer_raws, 0, _raw_del);
			}
			_offline_dirty = true;
		}
		pending_batch = [];
		request_id = -1;
		retry_after_time = 0;
		retry_backoff_ms = 0;
		save_offline();

		if (_flush_queued || array_length(event_buffer) >= batch_limit) {
			var _use_force = _flush_queued_force;
			_flush_queued = false;
			_flush_queued_force = false;
			flush_events(_use_force);
		}
	},

	send_room_capture_tile: function(_room_name, _base64_data, _tx, _ty) {
		var _payload = {
			game_id: global.logludo_settings.game_ID,
			game_version: GM_version,
			room_name: _room_name,
			image_base64: _base64_data,
			tile_x: _tx,
			tile_y: _ty
		};

		var _json = json_stringify(_payload);
		var _headers = ds_map_create();
		ds_map_add(_headers, "Content-Type", "application/json");
		if (logludo_is_dev()) {
			show_debug_message(">> LOGLUDO: Sent Tile (" + string(_tx) + ", " + string(_ty) + ")");
		}

		var _req = http_request(global.logludo_settings.api_url + "/capture", "POST", _headers, _json);
		capture_active_requests++;
		variable_struct_set(capture_request_ids, string(_req), true);
		ds_map_destroy(_headers);
	},

	send_room_manifest: function(_room_name, _width, _height, _tileSize, _cols, _rows) {
		var _payload = {
			game_id: global.logludo_settings.game_ID,
			game_version: GM_version,
			room_name: _room_name,
			manifest: {
				width: _width,
				height: _height,
				tileSize: _tileSize,
				columns: _cols,
				rows: _rows
			}
		};

		var _json = json_stringify(_payload);
		var _headers = ds_map_create();
		ds_map_add(_headers, "Content-Type", "application/json");
		if (logludo_is_dev()) {
			show_debug_message(">> LOGLUDO: Sent Room Manifest!");
		}

		var _req = http_request(global.logludo_settings.api_url + "/capture", "POST", _headers, _json);
		capture_active_requests++;
		variable_struct_set(capture_request_ids, string(_req), true);
		ds_map_destroy(_headers);
	},

	/// @desc Start a SceneLytics capture of the current room (dev builds only).
	capture_room: function() {
		if (!logludo_is_dev()) return false;
		if (!initialized) init();
		if (_disabled) return false;
		var _ctrl = _ensure_controller();
		if (_ctrl == noone) return false;
		if (_ctrl.capture_state != 0) return false;

		var _rname = room_get_name(room);
		_log("info", ">> LOGLUDO: Capturing current room (" + _rname + ")...");
		_ctrl.capture_room_name = _rname;
		_ctrl.capture_tile_size = 3000;
		_ctrl.capture_cols = ceil(room_width / _ctrl.capture_tile_size);
		_ctrl.capture_rows = ceil(room_height / _ctrl.capture_tile_size);
		_ctrl.capture_tx = 0;
		_ctrl.capture_ty = 0;
		_ctrl.capture_prev_view_enabled = view_enabled;
		_ctrl.capture_prev_view_visible_0 = view_visible[0];
		_ctrl.capture_prev_view_visible_7 = view_visible[7];
		_ctrl.capture_prev_view_camera_7 = view_camera[7];
		_ctrl.capture_prev_view_surface_7 = view_surface_id[7];
		_ctrl.capture_state = 1;
		return true;
	},

	/// @desc Start a SceneLytics full-game capture tour across all rooms (dev builds only).
	capture_all_rooms: function() {
		if (!logludo_is_dev()) return false;
		if (!initialized) init();
		if (_disabled) return false;
		var _ctrl = _ensure_controller();
		if (_ctrl == noone) return false;
		if (_ctrl.auto_capture_mode || _ctrl.auto_capture_restart_pending || _ctrl.capture_state != 0) return false;

		_log("info", ">> LOGLUDO: Starting SceneLytics full-game room capture...");
		capture_queue.active = true;
		capture_queue.completed_rooms = [];
		capture_queue.skipped_rooms = [];
		capture_queue.attempting_room = room_get_name(room_first);
		save_capture_queue();

		_ctrl.auto_capture_mode = true;
		_ctrl.auto_capture_timer = 0;
		_ctrl.auto_capture_redirect_hops = 0;
		room_goto(room_first);
		return true;
	},

	/// @desc Record an unhandled exception to logludo_crash.json (usable inside custom exception_unhandled_handler callbacks).
	handle_exception: function(_ex, _show_dialog = undefined) {
		var _scene_name = room_exists(room) ? room_get_name(room) : "unknown";
		if (_get_setting("capture_crashes", true)) {
			var _crash_data = {
				severity: "fatal_crash",
				message: _ex.message,
				stack_trace: _ex.longMessage,
				current_scene: _scene_name
			};
			logludo_file_write_all("logludo_crash.json", json_stringify(_crash_data));
		}

		if (logludo_is_dev() && capture_queue.active) {
			var _failed_room = (capture_queue.attempting_room != "") ? capture_queue.attempting_room : _scene_name;
			if (_failed_room != "" && _failed_room != "unknown") {
				mark_capture_room_skipped(_failed_room);
			} else {
				capture_queue.attempting_room = "";
				save_capture_queue();
			}
			_log("info", ">> LOGLUDO: Room '" + string(_failed_room) + "' crashed during capture! Skipping and restarting...");
			game_restart();
			return 0;
		}

		var _should_show = is_bool(_show_dialog) ? _show_dialog : _get_setting("show_crash_dialog", undefined);
		if (is_undefined(_should_show)) {
			_should_show = logludo_is_dev();
		}
		if (_should_show) {
			show_message(_ex.longMessage);
		}
		return 0;
	}
};

// Crash Catcher: Writes crash data to local file and sends on next boot (enabled by default)
if (LOGLUDO._get_setting("capture_crashes", true)) {
	exception_unhandled_handler(function(ex) {
		if (variable_global_exists("logludo_sdk")) {
			return LOGLUDO.handle_exception(ex);
		}
		return 0;
	});
}

#region AUTOMATIC BOOTSTRAPPER

var _logludo_init = time_source_create(time_source_global, 1, time_source_units_frames, function() {
	if (variable_global_exists("logludo_sdk")) {
		LOGLUDO._ensure_controller();
	}
});
time_source_start(_logludo_init);

var _logludo_save = time_source_create(time_source_global, 5, time_source_units_seconds, function() {
	if (variable_global_exists("logludo_sdk") && !LOGLUDO._disabled) {
		LOGLUDO.save_offline();
	}
}, [], -1);
time_source_start(_logludo_save);

#endregion
