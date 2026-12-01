/* ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ 
* LOGLUDO SDK by Logludo LLC
* ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ 
*/

#macro LOGLUDO global.logludo_sdk

global.logludo_settings = {
	api_url: "https://api.logludo.com/v0",
	game_ID: "__LOGLUDO_INJECT_GAME_ID_HERE__"
};

function logludo_file_read_all(_filename) {
	if (!file_exists(_filename)) return "";
	var _f = file_text_open_read(_filename);
	var _str = "";
	while (!file_text_eof(_f)) {
		_str += file_text_read_string(_f);
		file_text_readln(_f);
	}
	file_text_close(_f);
	return _str;
}

function logludo_file_write_all(_filename, _str) {
	var _f = file_text_open_write(_filename);
	file_text_write_string(_f, _str);
	file_text_close(_f);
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

function logludo_minify_path(_raw_path, _ax = 0, _ay = 0, _cur_x = undefined, _cur_y = undefined) {
	if (!is_array(_raw_path)) return "";
	var _raw_len = array_length(_raw_path);
	var _pts = [];

	// 1. Offset by anchor and deduplicate stationary points (< 0.75px movement)
	for (var _i = 0; _i < _raw_len; _i++) {
		var _p = _raw_path[_i];
		if (!is_array(_p) || array_length(_p) < 2) continue;
		var _px = _p[0] - _ax;
		var _py = _p[1] - _ay;
		var _plen = array_length(_pts);
		if (_plen == 0) {
			array_push(_pts, [_px, _py]);
		} else {
			var _prev = _pts[_plen - 1];
			if (abs(_px - _prev[0]) >= 0.75 || abs(_py - _prev[1]) >= 0.75) {
				array_push(_pts, [_px, _py]);
			}
		}
	}

	// Ensure final event coordinate is included if it moved since the last sampled step
	if (!is_undefined(_cur_x) && !is_undefined(_cur_y)) {
		var _plen = array_length(_pts);
		if (_plen == 0) {
			array_push(_pts, [_cur_x, _cur_y]);
		} else {
			var _last = _pts[_plen - 1];
			if (abs(_cur_x - _last[0]) >= 0.75 || abs(_cur_y - _last[1]) >= 0.75) {
				array_push(_pts, [_cur_x, _cur_y]);
			}
		}
	}

	var _n = array_length(_pts);
	if (_n < 2) return "";

	// 2. Simplify collinear/near-straight segments via iterative Ramer-Douglas-Peucker (1.5px tolerance)
	var _keep = array_create(_n, true);
	if (_n > 2) {
		for (var _k = 1; _k < _n - 1; _k++) _keep[_k] = false;
		var _stack = [[0, _n - 1]];
		var _eps_sq = 2.25;
		while (array_length(_stack) > 0) {
			var _seg = array_pop(_stack);
			var _i0 = _seg[0];
			var _i1 = _seg[1];
			if (_i1 - _i0 <= 1) continue;
			var _x0 = _pts[_i0][0];
			var _y0 = _pts[_i0][1];
			var _x1 = _pts[_i1][0];
			var _y1 = _pts[_i1][1];
			var _dx = _x1 - _x0;
			var _dy = _y1 - _y0;
			var _len_sq = _dx * _dx + _dy * _dy;
			var _max_d_sq = -1;
			var _max_idx = -1;
			for (var _j = _i0 + 1; _j < _i1; _j++) {
				var _qx = _pts[_j][0];
				var _qy = _pts[_j][1];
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
			_out += logludo_fmt_coord(_pts[_k][0]) + "," + logludo_fmt_coord(_pts[_k][1]);
		}
	}
	return _out;
}

function logludo_cleanup_capture_view(_inst) {
	if (_inst.capture_surface != -1 && surface_exists(_inst.capture_surface)) {
		view_surface_id[7] = -1;
		surface_free(_inst.capture_surface);
		_inst.capture_surface = -1;
	}
	view_visible[7] = _inst.capture_prev_view_visible_7;
	view_surface_id[7] = -1;
	if (view_camera[7] != -1) {
		camera_destroy(view_camera[7]);
		view_camera[7] = -1;
	}
	if (!_inst.capture_prev_view_enabled) {
		view_visible[0] = _inst.capture_prev_view_visible_0;
	}
	view_enabled = _inst.capture_prev_view_enabled;
}

LOGLUDO = {
	initialized: false,
	session_id: "",
	is_first_session_today: false,
	cached_domain: "",

	bucket: 1,
	device_id: "",
	days_since_install: 0, 

	session_count: 0,
	active_mask: 0,
	first_open_date: 0,
	install_time: 0,
	completed_funnel_steps: [],
	completed_funnel_dropoffs: [],

	event_buffer: [],     
	pending_batch: [],    
	batch_limit: 10,      
	request_id: -1,       
	capture_active_requests: 0,
	capture_request_ids: {},
	recent_event_history: [],
	dedup_window_ms: 2000,
	dedup_history_limit: 32,
	retry_after_time: 0,
	retry_backoff_ms: 0,
	
	active_experiments: [],
	experiment_flags: {},
	experiment_request_id: -1,
	experiments_loaded: false,
	default_experiment_percentage: 50,
	_experiment_ready_callbacks: [],
	_experiment_warned: {},

	is_experiments_ready: function() {
		if (!initialized) init();
		return experiments_loaded;
	},

	_hash_experiment_bucket: function(_name) {
		var _dev_id = (device_id != "") ? device_id : string(first_open_date);
		var _seed = string(_dev_id) + ":" + string(_name);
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
		if (experiments_loaded) {
			_callback();
			return;
		}
		array_push(_experiment_ready_callbacks, _callback);
		if (_timeout_ms > 0) {
			var _ts = time_source_create(time_source_global, max(0.05, _timeout_ms / 1000), time_source_units_seconds, function() {
				if (variable_global_exists("logludo_sdk")) {
					// Keep experiments_loaded false if HTTP still hasn't returned so callbacks get default-% fallback
					LOGLUDO._flush_experiment_callbacks();
				}
			});
			time_source_start(_ts);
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

		// Determine explicit boolean fallback and optional default percentage if server flags haven't arrived yet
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

			// Lock the fallback decision into session state so repeated calls and outbound events match what the player saw
			if (!is_struct(experiment_flags)) experiment_flags = {};
			variable_struct_set(experiment_flags, _name, _assigned);
			if (_assigned && !_has_item(active_experiments, _name)) {
				array_push(active_experiments, _name);
			}

			if (GM_build_type == "run" || debug_mode) {
				if (!is_struct(_experiment_warned) || !variable_struct_exists(_experiment_warned, _name)) {
					if (!is_struct(_experiment_warned)) _experiment_warned = {};
					variable_struct_set(_experiment_warned, _name, true);
					show_debug_message(">> LOGLUDO: experiment(\"" + string(_name) + "\") assigned locally at " + string(_pct_to_use) + "% default (" + (_assigned ? "experiment/true" : "control/false") + ") while awaiting server flags.");
				}
			}
			return _assigned;
		}

		if (!experiments_loaded && (GM_build_type == "run" || debug_mode)) {
			if (!is_struct(_experiment_warned) || !variable_struct_exists(_experiment_warned, _name)) {
				if (!is_struct(_experiment_warned)) _experiment_warned = {};
				variable_struct_set(_experiment_warned, _name, true);
				show_debug_message(">> LOGLUDO WARNING: experiment(\"" + string(_name) + "\") called before server experiments loaded; returning default (" + string(_explicit_default) + ").");
			}
		}
		return _explicit_default;
	},

	fetch_experiments: function() {
		if (global.logludo_settings.game_ID == "" || string_pos("INJECT_GAME_ID", global.logludo_settings.game_ID) > 0) {
			experiments_loaded = true;
			_flush_experiment_callbacks();
			return;
		}
		var _dev_id = (device_id != "") ? device_id : string(first_open_date);
		var _url = global.logludo_settings.api_url + "/experiments?game_id=" + string(global.logludo_settings.game_ID) + "&bucket=" + string(bucket) + "&device_id=" + string(_dev_id);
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
		if (array_length(active_experiments) > 0 && !variable_struct_exists(_payload, "experiments")) {
			var _exp_copy = [];
			array_copy(_exp_copy, 0, active_experiments, 0, array_length(active_experiments));
			variable_struct_set(_payload, "experiments", _exp_copy);
		}
		if (is_struct(experiment_flags) && variable_struct_names_count(experiment_flags) > 0 && !variable_struct_exists(_payload, "experiment_flags")) {
			variable_struct_set(_payload, "experiment_flags", _clone_experiment_flags());
		}
	},
	
	events_this_second: 0,
	last_event_second: 0,
	last_flush_time: 0,
	
	tracked_paths: {},
	active_links: {},
	_link_seq: 0,
	
	scenelytics_dev: {
		game_id: "",
		last_capture_time: 0,
		captured_rooms: []
	},

	capture_queue: {
		game_id: "",
		active: false,
		attempting_room: "",
		completed_rooms: [],
		skipped_rooms: []
	},
	
	track_path: function(_inst, _max_length = 60) {
		variable_struct_set(tracked_paths, string(_inst), { inst: _inst, path: [], max_len: _max_length, dead_frames: 0 });
	},
	
	stop_tracking_path: function(_inst) {
		variable_struct_remove(tracked_paths, string(_inst));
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
		if (variable_struct_exists(active_links, _key)) {
			return variable_struct_get(active_links, _key);
		}
		return undefined;
	},

	clear_link: function(_scope = "default") {
		var _key = string(_scope);
		if (variable_struct_exists(active_links, _key)) {
			variable_struct_remove(active_links, _key);
		}
	},
	
	_aggregates: {},
	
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
		
		var _agg = variable_struct_get(_aggregates, _name);
		var _result = undefined;
		
		if (_agg.type == "sum") {
			_result = _agg.value;
		} else if (_agg.type == "average") {
			_result = (_agg.count > 0) ? (_agg.sum / _agg.count) : 0;
		} else if (_agg.type == "frequency") {
			var _keys = variable_struct_get_names(_agg.map);
			var _arr = [];
			for(var i = 0; i < array_length(_keys); i++) {
				var _k = _keys[i];
				array_push(_arr, { item: _k, count: variable_struct_get(_agg.map, _k) });
			}
			
			// Native C++ sort
			array_sort(_arr, function(a, b) { return b.count - a.count; });
			if (array_length(_arr) > 10) array_resize(_arr, 10);
			_result = _arr;
		}
		
		variable_struct_remove(_aggregates, _name);
		return _result;
	},

	aggregate_get_all: function(_pop = false) {
		var _res = {};
		var _names = variable_struct_get_names(_aggregates);
		for (var i = 0; i < array_length(_names); i++) {
			var _k = _names[i];
			var _agg = variable_struct_get(_aggregates, _k);
			if (_agg.type == "sum") {
				variable_struct_set(_res, _k, _agg.value);
			} else if (_agg.type == "average") {
				variable_struct_set(_res, _k, (_agg.count > 0) ? (_agg.sum / _agg.count) : 0);
			} else if (_agg.type == "frequency") {
				var _keys = variable_struct_get_names(_agg.map);
				var _arr = [];
				for (var j = 0; j < array_length(_keys); j++) {
					var _item = _keys[j];
					array_push(_arr, { item: _item, count: variable_struct_get(_agg.map, _item) });
				}
				array_sort(_arr, function(a, b) { return b.count - a.count; });
				if (array_length(_arr) > 10) array_resize(_arr, 10);
				variable_struct_set(_res, _k, _arr);
			}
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
			device_id: device_id,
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
		initialized = true;

		var _now = logludo_get_unix_time();
		session_id = "sess_" + string(_now) + "_" + string(get_timer());
		last_flush_time = current_time;
		recent_event_history = [];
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
				}
			} catch(e) {}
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
					if (variable_struct_exists(_device_data, "device_id") && is_string(_device_data.device_id)) device_id = _device_data.device_id;
					if (variable_struct_exists(_device_data, "install_time")) install_time = _device_data.install_time;
					if (variable_struct_exists(_device_data, "session_count")) session_count = _device_data.session_count;
					if (variable_struct_exists(_device_data, "active_mask")) active_mask = _device_data.active_mask;
					if (variable_struct_exists(_device_data, "first_open_date")) first_open_date = _device_data.first_open_date;
					if (variable_struct_exists(_device_data, "completed_funnel_steps") && is_array(_device_data.completed_funnel_steps)) {
						completed_funnel_steps = _device_data.completed_funnel_steps;
					} else {
						completed_funnel_steps = [];
					}
					if (variable_struct_exists(_device_data, "completed_funnel_dropoffs") && is_array(_device_data.completed_funnel_dropoffs)) {
						completed_funnel_dropoffs = _device_data.completed_funnel_dropoffs;
					} else {
						completed_funnel_dropoffs = [];
					}
				
					if (!is_real(first_open_date) || first_open_date < 1000000000) {
						first_open_date = _now;
					}
				
					var _last_session_date = variable_struct_exists(_device_data, "last_session_date") ? _device_data.last_session_date : "";
					if (_last_session_date != _today_str) {
						is_first_session_today = true;
					}
				}
			} catch(e) {
				_reset_device_data = true;
			}
		} else {
			_reset_device_data = true;
		}
	
		if (_reset_device_data) {
			bucket = irandom_range(1, 10);
			first_open_date = _now;
			device_id = "dev_" + string(_now) + "_" + string(irandom_range(100000, 999999)) + "_" + string(get_timer());
			session_count = 0;
			active_mask = 0;
			install_time = _now;
			is_first_session_today = true;
			completed_funnel_steps = [];
			completed_funnel_dropoffs = [];
		} else if (device_id == "") {
			device_id = "dev_" + string(first_open_date) + "_" + string(irandom_range(100000, 999999)) + "_" + string(get_timer());
		}
	
		// Current session calculations
		session_count += 1;
		days_since_install = max(0, floor((_now - first_open_date) / 86400));
	
		// Bit shift for 30-day retention mask
		if (days_since_install <= 30) {
			active_mask = active_mask | (1 << days_since_install);
		}
	
		save_device_data();
		
		// 3. Dev SceneLytics Cache
		if (GM_build_type == "run" || debug_mode) {
			load_scenelytics_dev();
			load_capture_queue();
		}

		// 4. Load Cached Experiments & Fetch Latest Flags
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
			} catch(e) {}
		}
		fetch_experiments();
	},

	load_scenelytics_dev: function() {
		var _str = logludo_file_read_all("logludo_scenelytics_dev.json");
		if (_str != "") {
			try {
				var _data = json_parse(_str);
				if (is_struct(_data) && variable_struct_exists(_data, "game_id") && _data.game_id == global.logludo_settings.game_ID) {
					if (variable_struct_exists(_data, "last_capture_time")) scenelytics_dev.last_capture_time = _data.last_capture_time;
					if (variable_struct_exists(_data, "captured_rooms") && is_array(_data.captured_rooms)) scenelytics_dev.captured_rooms = _data.captured_rooms;
					scenelytics_dev.game_id = _data.game_id;
					return;
				}
			} catch(e) {}
		}
		scenelytics_dev.game_id = global.logludo_settings.game_ID;
		scenelytics_dev.last_capture_time = 0;
		scenelytics_dev.captured_rooms = [];
	},
	
	save_scenelytics_dev: function() {
		scenelytics_dev.game_id = global.logludo_settings.game_ID;
		logludo_file_write_all("logludo_scenelytics_dev.json", json_stringify(scenelytics_dev));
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
			} catch(e) {}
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
			var _rname = room_get_name(_r);
			if (!is_capture_room_handled(_rname)) {
				return _r;
			}
			_r = room_next(_r);
			_guard++;
		}
		return -1;
	},

	save_offline: function() {
		logludo_file_write_all("logludo_offline.json", json_stringify(event_buffer));
	},

	send_action: function(_category, _action, _payload = {}) {
		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "action", _action);
		send_event(_category, _payload);
	},

	funnel_step: function(_step_id, _payload = {}) {
		if (!initialized) init();
		if (is_undefined(_step_id)) return;
		var _step_key = string_lower(string(_step_id));
		if (_step_key == "") return;

		// Privacy-preserving once-per-install guard: each funnel step fires at most once per user without any user ID
		if (_has_item(completed_funnel_steps, _step_key)) {
			return;
		}

		var _prior = [];
		array_copy(_prior, 0, completed_funnel_steps, 0, array_length(completed_funnel_steps));
		array_push(completed_funnel_steps, _step_key);
		save_device_data();

		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "step_id", _step_id);
		variable_struct_set(_payload, "step_name", _step_id);
		variable_struct_set(_payload, "funnel_once", true);
		if (!variable_struct_exists(_payload, "prior_steps")) {
			variable_struct_set(_payload, "prior_steps", _prior);
		}
		send_action("progression", "funnel_step", _payload);
	},

	funnel_dropoff: function(_step_id, _reason = "abandoned", _payload = {}) {
		if (!initialized) init();
		if (is_undefined(_step_id)) return;
		var _step_key = string_lower(string(_step_id));
		if (_step_key == "") return;

		// Skip dropoff if user already completed this step or already reported dropoff for it
		if (_has_item(completed_funnel_steps, _step_key) || _has_item(completed_funnel_dropoffs, _step_key)) {
			return;
		}
		array_push(completed_funnel_dropoffs, _step_key);
		save_device_data();

		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "step_id", _step_id);
		variable_struct_set(_payload, "step_name", _step_id);
		variable_struct_set(_payload, "dropoff_reason", _reason);
		variable_struct_set(_payload, "funnel_once", true);
		send_action("progression", "dropoff", _payload);
	},

	send_event: function(_name, _payload) {
		if (!initialized) init();
		// Rate limiting: max 20 events/sec (exempting session lifecycle, errors, monetization, and guarded funnel steps)
		var _current_sec = current_time div 1000;
		if (_current_sec != last_event_second) {
			last_event_second = _current_sec;
			events_this_second = 0;
		}
		events_this_second++;
		
		if (!is_struct(_payload)) _payload = {};
		var _is_funnel = (variable_struct_exists(_payload, "funnel_once") && _payload.funnel_once);
		var _is_critical = (_name == "session_start" || _name == "session_end" || _name == "error" || _name == "monetization" || _is_funnel);
		if (events_this_second > 20 && !_is_critical) return;
		if (array_length(event_buffer) >= (_is_critical ? 400 : 150)) return;
		
		// Spatial data extraction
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
		
		var _ax = instance_exists(obj_LOGLUDO) ? obj_LOGLUDO.x : 0;
		var _ay = instance_exists(obj_LOGLUDO) ? obj_LOGLUDO.y : 0;

		if (variable_struct_exists(_payload, "scenelytics")) {
			var _scene = variable_struct_get(_payload, "scenelytics");
			
			// Move root coords & link metadata to scenelytics for backward compatibility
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
			
			// Spatial anchor offset & rounding (single pass)
			if (variable_struct_exists(_scene, "x")) _scene.x = round((_scene.x - _ax) * 100) / 100;
			if (variable_struct_exists(_scene, "y")) _scene.y = round((_scene.y - _ay) * 100) / 100;
			if (variable_struct_exists(_scene, "endX")) _scene.endX = round((_scene.endX - _ax) * 100) / 100;
			if (variable_struct_exists(_scene, "endY")) _scene.endY = round((_scene.endY - _ay) * 100) / 100;
			
			if (!variable_struct_exists(_payload, "room_name")) {
				variable_struct_set(_payload, "room_name", room_exists(room) ? room_get_name(room) : "unknown");
			}
		}
		
		var _bt = (GM_build_type == "run" || debug_mode) ? "run" : "build";
		variable_struct_set(_payload, "build_type", _bt);

		// Attach web hosting domain when running in a browser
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

		// Attach active experiments & variant flags (true=experiment, false=control) to all outbound payloads
		_attach_experiment_context(_payload);

		// Compute canonical deduplication key BEFORE attaching volatile recent_path breadcrumbs
		var _dedup_str = json_stringify(_payload);
		
		// 1) Deduplicate against unsent buffered events
		var _buf_len = array_length(event_buffer);
		var _check_start = max(0, _buf_len - 20);
		for (var i = _buf_len - 1; i >= _check_start; i--) {
			var _existing = event_buffer[i];
			if (_existing.event_name == _name && variable_struct_exists(_existing, "_raw") && _existing._raw == _dedup_str) {
				return; // Drop exact duplicate
			}
		}

		// 2) Deduplicate against recently sent/accepted events (persists across clear_pending flushes)
		var _dedup_key = _name + "|" + _dedup_str;
		var _hist_len = array_length(recent_event_history);
		for (var i = _hist_len - 1; i >= 0; i--) {
			var _entry = recent_event_history[i];
			if (current_time - _entry.time >= dedup_window_ms) {
				array_delete(recent_event_history, i, 1);
			} else if (_entry.key == _dedup_key) {
				_entry.time = current_time; // Refresh sliding window to suppress continuous loop spam
				return;
			}
		}

		array_push(recent_event_history, { key: _dedup_key, time: current_time });
		if (array_length(recent_event_history) > dedup_history_limit) {
			array_delete(recent_event_history, 0, 1);
		}

		// Attach minified recent movement path only after deduplication passes
		if (variable_struct_exists(_payload, "scenelytics") && !is_undefined(_track_to_extract)) {
			var _scene = variable_struct_get(_payload, "scenelytics");
			var _inst_str = string(_track_to_extract);
			if (is_struct(_scene) && variable_struct_exists(tracked_paths, _inst_str)) {
				var _tracker = variable_struct_get(tracked_paths, _inst_str);
				var _cur_x = variable_struct_exists(_scene, "x") ? _scene.x : undefined;
				var _cur_y = variable_struct_exists(_scene, "y") ? _scene.y : undefined;
				var _minified = logludo_minify_path(_tracker.path, _ax, _ay, _cur_x, _cur_y);
				if (_minified != "") {
					variable_struct_set(_scene, "recent_path", _minified);
				}
			}
		}

		var _body = {
			game_id:		global.logludo_settings.game_ID,
			game_version:	GM_version,
			session_id:		session_id,
			event_name:		_name,
			payload:		_payload,
			_raw:			_dedup_str
		};
	
		array_push(event_buffer, _body);
	
		var _is_dev = (GM_build_type == "run" || debug_mode);
		if (_is_dev || array_length(event_buffer) >= batch_limit) {
			if (request_id == -1 && current_time >= retry_after_time) {
				flush_events();
			}
		}
	},

	flush_events: function(_force = false) {
		var _total = array_length(event_buffer);
		if (_total == 0 || request_id != -1) return;
		if (!_force && current_time < retry_after_time) return;
	
		last_flush_time = current_time;
		pending_batch = [];
		var _count = min(_total, 50);
		for (var i = 0; i < _count; i++) {
			var _evt = event_buffer[i];
			array_push(pending_batch, {
				game_id: _evt.game_id,
				game_version: _evt.game_version,
				session_id: _evt.session_id,
				event_name: _evt.event_name,
				payload: _evt.payload
			});
		}
	
		var _json = json_stringify(pending_batch);
		show_debug_message(">> LOGLUDO PACKET OUTBOUND: " + _json);
	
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
		}
		pending_batch = [];
		request_id = -1;
		retry_after_time = 0;
		retry_backoff_ms = 0;
		save_offline(); 
		if (array_length(event_buffer) >= batch_limit) flush_events();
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
		show_debug_message(">> LOGLUDO: Sent Tile (" + string(_tx) + ", " + string(_ty) + ")");
		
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
		show_debug_message(">> LOGLUDO: Sent Room Manifest!");
		
		var _req = http_request(global.logludo_settings.api_url + "/capture", "POST", _headers, _json);
		capture_active_requests++;
		variable_struct_set(capture_request_ids, string(_req), true);
		ds_map_destroy(_headers);
	}
};

// Crash Catcher: Writes crash data to local file and sends on next boot
exception_unhandled_handler(function(ex) {
	var _scene_name = room_exists(room) ? room_get_name(room) : "unknown";
	var _crash_data = {
		severity: "fatal_crash",
		message: ex.message,
		stack_trace: ex.longMessage,
		current_scene: _scene_name
	};
	logludo_file_write_all("logludo_crash.json", json_stringify(_crash_data));

	// If a dev SceneLytics full-game capture tour is active, skip the crashed room and restart to keep capturing
	if ((GM_build_type == "run" || debug_mode) && variable_global_exists("logludo_sdk") && LOGLUDO.capture_queue.active) {
		var _failed_room = LOGLUDO.capture_queue.attempting_room != "" ? LOGLUDO.capture_queue.attempting_room : _scene_name;
		if (_failed_room != "" && _failed_room != "unknown") {
			LOGLUDO.mark_capture_room_skipped(_failed_room);
		} else {
			LOGLUDO.capture_queue.attempting_room = "";
			LOGLUDO.save_capture_queue();
		}
		show_debug_message(">> LOGLUDO: Room '" + string(_failed_room) + "' crashed during capture! Skipping and restarting...");
		game_restart();
		return 0;
	}

	show_message(ex.longMessage);
	return 0;
});

#region AUTOMATIC BOOTSTRAPPER

var _logludo_init = time_source_create(time_source_global, 1, time_source_units_frames, function() {
	if (!instance_exists(obj_LOGLUDO)) {
		instance_create_depth(0, 0, 0, obj_LOGLUDO);
	}
});
time_source_start(_logludo_init);

var _logludo_save = time_source_create(time_source_global, 5, time_source_units_seconds, function() {
	if (variable_global_exists("logludo_sdk")) {
		LOGLUDO.save_offline();
	}
}, [], -1);
time_source_start(_logludo_save);

#endregion
