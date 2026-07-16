/// @description Initialize Demo UI
last_send_time_string = "Never";
last_request_id = -1;
send_status = "Idle";
is_dragging = false;
drag_start_x = -1;
drag_start_y = -1;

view_enabled = true;
view_visible[0] = true;
var _cam = view_camera[0];
var _cw = camera_get_view_width(_cam);
var _ch = camera_get_view_height(_cam);
if (_cw == 0) _cw = window_get_width();
if (_ch == 0) _ch = window_get_height();

// Zoom in 2x
_cw = _cw / 2;
_ch = _ch / 2;
camera_set_view_size(_cam, _cw, _ch);

// Random position
var _rx = irandom_range(0, max(0, room_width - _cw));
var _ry = irandom_range(0, max(0, room_height - _ch));
camera_set_view_pos(_cam, _rx, _ry);

x = _rx + _cw / 2;
y = _ry + _ch / 2;

// Enable Path Tracking for the demo object!
if (variable_global_exists("logludo_sdk")) {
    LOGLUDO.track_path(id, 120); // Track 2 seconds of path
}
