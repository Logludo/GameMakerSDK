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

LOGLUDO = {
	session_id: "",
	is_first_session_today: false,

	bucket: 1,
	days_since_install: 0, 

	session_count: 0,
	active_mask: 0,
	first_open_date: 0,

	event_buffer: [],     
	pending_batch: [],    
	batch_limit: 10,      
	request_id: -1,       
	capture_active_requests: 0,
	capture_request_ids: {},
	
	active_experiments: [],
	experiment_flags: {},
	experiment_request_id: -1,

	experiment: function(_name, _default_val = false) {
		if (variable_struct_exists(experiment_flags, _name)) {
			return variable_struct_get(experiment_flags, _name);
		}
		for (var i = 0; i < array_length(active_experiments); i++) {
			if (active_experiments[i] == _name) return true;
		}
		return _default_val;
	},

	fetch_experiments: function() {
		if (global.logludo_settings.game_ID == "" || global.logludo_settings.game_ID == "__LOGLUDO_INJECT_GAME_ID_HERE__") return;
		var _url = global.logludo_settings.api_url + "/experiments?game_id=" + string(global.logludo_settings.game_ID) + "&bucket=" + string(bucket) + "&device_id=" + string(first_open_date);
		var _headers = ds_map_create();
		experiment_request_id = http_request(_url, "GET", _headers, "");
		ds_map_destroy(_headers);
	},
	
	events_this_second: 0,
	last_event_second: 0,
	last_flush_time: 0,
	
	tracked_paths: {},
	
	scenelytics_dev: {
		game_id: "",
		last_capture_time: 0,
		captured_rooms: []
	},
	
	track_path: function(_inst, _max_length = 60) {
		variable_struct_set(tracked_paths, string(_inst), { inst: _inst, path: [], max_len: _max_length });
	},
	
	stop_tracking_path: function(_inst) {
		variable_struct_remove(tracked_paths, string(_inst));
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

	init: function() {
		var _now = logludo_get_unix_time();
		session_id = "sess_" + string(_now) + "_" + string(get_timer());
		last_flush_time = current_time;
		
		// 1. Load Unsent Log Events
		var _off_str = logludo_file_read_all("logludo_offline.json");
		if (_off_str != "") {
			try {
				var _saved = json_parse(_off_str);
				if (is_array(_saved)) event_buffer = _saved;
			} catch(e) {}
		}
	
		// 2. Handle Device Identity & Cohorts
		var _install_time = _now;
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
					if (variable_struct_exists(_device_data, "install_time")) _install_time = _device_data.install_time;
					if (variable_struct_exists(_device_data, "session_count")) session_count = _device_data.session_count;
					if (variable_struct_exists(_device_data, "active_mask")) active_mask = _device_data.active_mask;
					if (variable_struct_exists(_device_data, "first_open_date")) first_open_date = _device_data.first_open_date;
				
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
			session_count = 0;
			active_mask = 0;
			_install_time = _now;
			is_first_session_today = true;
		}
	
		// Current session calculations
		session_count += 1;
		days_since_install = max(0, floor((_now - first_open_date) / 86400));
	
		// Bit shift for 30-day retention mask
		if (days_since_install <= 30) {
			active_mask = active_mask | (1 << days_since_install);
		}
	
		var _device_data = {
			game_id: global.logludo_settings.game_ID,
			bucket: bucket,
			install_time: _install_time,
			session_count: session_count,
			active_mask: active_mask,
			first_open_date: first_open_date,
			last_session_date: _today_str
		};
	
		logludo_file_write_all("logludo_device.json", json_stringify(_device_data));
		
		// 3. Dev SceneLytics Cache
		if (GM_build_type == "run" || debug_mode) {
			load_scenelytics_dev();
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

	save_offline: function() {
		logludo_file_write_all("logludo_offline.json", json_stringify(event_buffer));
	},

	send_action: function(_category, _action, _payload = {}) {
		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "action", _action);
		send_event(_category, _payload);
	},

	funnel_step: function(_step_id, _payload = {}) {
		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "step_id", _step_id);
		variable_struct_set(_payload, "step_name", _step_id);
		send_action("progression", "funnel_step", _payload);
	},

	funnel_dropoff: function(_step_id, _reason = "abandoned", _payload = {}) {
		if (!is_struct(_payload)) _payload = {};
		variable_struct_set(_payload, "step_id", _step_id);
		variable_struct_set(_payload, "step_name", _step_id);
		variable_struct_set(_payload, "dropoff_reason", _reason);
		send_action("progression", "dropoff", _payload);
	},

	send_event: function(_name, _payload) {
		// Rate limiting: max 20 events/sec (exempting critical lifecycle events)
		var _current_sec = current_time div 1000;
		if (_current_sec != last_event_second) {
			last_event_second = _current_sec;
			events_this_second = 0;
		}
		events_this_second++;
		
		var _is_critical = (_name == "session_start" || _name == "session_end" || _name == "error" || _name == "progression" || _name == "monetization");
		if (events_this_second > 20 && !_is_critical) return;
		if (array_length(event_buffer) >= 150 && !_is_critical) return;

		if (!is_struct(_payload)) _payload = {};
		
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
		
		var _has_coords = (variable_struct_exists(_payload, "x") || variable_struct_exists(_payload, "y") || variable_struct_exists(_payload, "endX") || variable_struct_exists(_payload, "endY") || (!is_undefined(_track_to_extract) && instance_exists(_track_to_extract)));
		if (_has_coords && !variable_struct_exists(_payload, "scenelytics")) {
			variable_struct_set(_payload, "scenelytics", {});
		}
		
		if (variable_struct_exists(_payload, "scenelytics")) {
			var _scene = variable_struct_get(_payload, "scenelytics");
			
			// Move root coords to scenelytics for backward compatibility
			if (variable_struct_exists(_payload, "x")) { _scene.x = _payload.x; variable_struct_remove(_payload, "x"); }
			if (variable_struct_exists(_payload, "y")) { _scene.y = _payload.y; variable_struct_remove(_payload, "y"); }
			if (variable_struct_exists(_payload, "endX")) { _scene.endX = _payload.endX; variable_struct_remove(_payload, "endX"); }
			if (variable_struct_exists(_payload, "endY")) { _scene.endY = _payload.endY; variable_struct_remove(_payload, "endY"); }
			
			if (!is_undefined(_track_to_extract) && instance_exists(_track_to_extract)) {
				if (!variable_struct_exists(_scene, "x")) _scene.x = _track_to_extract.x;
				if (!variable_struct_exists(_scene, "y")) _scene.y = _track_to_extract.y;
			}
			
			// Spatial anchor offset & rounding (single pass)
			var _ax = instance_exists(obj_LOGLUDO) ? obj_LOGLUDO.x : 0;
			var _ay = instance_exists(obj_LOGLUDO) ? obj_LOGLUDO.y : 0;
			if (variable_struct_exists(_scene, "x")) _scene.x = round((_scene.x - _ax) * 100) / 100;
			if (variable_struct_exists(_scene, "y")) _scene.y = round((_scene.y - _ay) * 100) / 100;
			if (variable_struct_exists(_scene, "endX")) _scene.endX = round((_scene.endX - _ax) * 100) / 100;
			if (variable_struct_exists(_scene, "endY")) _scene.endY = round((_scene.endY - _ay) * 100) / 100;
			
			if (!variable_struct_exists(_payload, "room_name")) {
				variable_struct_set(_payload, "room_name", room_exists(room) ? room_get_name(room) : "unknown");
			}
			
			// Attach recent movement path if tracked
			if (!is_undefined(_track_to_extract)) {
				var _inst_str = string(_track_to_extract);
				if (variable_struct_exists(tracked_paths, _inst_str)) {
					var _tracker = variable_struct_get(tracked_paths, _inst_str);
					var _path_copy = [];
					array_copy(_path_copy, 0, _tracker.path, 0, array_length(_tracker.path));
					variable_struct_set(_scene, "recent_path", _path_copy);
				}
			}
		}
		
		var _bt = (GM_build_type == "run" || debug_mode) ? "test" : "build";
		variable_struct_set(_payload, "build_type", _bt);

		// Attach active experiments to all outbound payloads
		if (array_length(active_experiments) > 0 && !variable_struct_exists(_payload, "experiments")) {
			variable_struct_set(_payload, "experiments", active_experiments);
		}

		var _payload_str = json_stringify(_payload);
		
		// Fast deduplication: check last 10 buffered events using cached payload string (0 extra stringifies)
		var _buf_len = array_length(event_buffer);
		var _check_start = max(0, _buf_len - 10);
		for (var i = _buf_len - 1; i >= _check_start; i--) {
			var _existing = event_buffer[i];
			if (_existing.event_name == _name && variable_struct_exists(_existing, "_raw") && _existing._raw == _payload_str) {
				return; // Drop exact duplicate
			}
		}

		var _body = {
			game_id:		global.logludo_settings.game_ID,
			game_version:	GM_version,
			session_id:		session_id,
			event_name:		_name,
			payload:		_payload,
			_raw:			_payload_str
		};
	
		array_push(event_buffer, _body);
	
		var _is_dev = (GM_build_type == "run" || debug_mode);
		if (_is_dev || array_length(event_buffer) >= batch_limit) {
			if (request_id == -1) {
				flush_events();
			}
		}
	},

	flush_events: function() {
		var _total = array_length(event_buffer);
		if (_total == 0 || request_id != -1) return;
	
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
	},

	clear_pending: function() {
		array_delete(event_buffer, 0, array_length(pending_batch));
		pending_batch = [];
		request_id = -1;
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
	var _crash_data = {
		severity: "fatal_crash",
		message: ex.message,
		stack_trace: ex.longMessage,
		current_scene: room_exists(room) ? room_get_name(room) : "unknown"
	};
	logludo_file_write_all("logludo_crash.json", json_stringify(_crash_data));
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
