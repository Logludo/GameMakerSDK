/// @description Track sending status
if (variable_global_exists("logludo_sdk")) {
    if (LOGLUDO.request_id != -1) {
        send_status = "Sending...";
        last_request_id = LOGLUDO.request_id;
    } else {
        if (last_request_id != -1) {
            // It was sending and now it's done
            send_status = "Sent";
            // Get current time formatted nicely
            var _h = string(current_hour);
            var _m = string(current_minute);
            var _s = string(current_second);
            if (string_length(_h) < 2) _h = "0" + _h;
            if (string_length(_m) < 2) _m = "0" + _m;
            if (string_length(_s) < 2) _s = "0" + _s;
            last_send_time_string = _h + ":" + _m + ":" + _s;
            last_request_id = -1;
        }
    }
}

// Camera panning
var _cam = view_camera[0];
if (_cam != -1) {
    var _cx = camera_get_view_x(_cam);
    var _cy = camera_get_view_y(_cam);
    var _angle = camera_get_view_angle(_cam);
    var _spd = 10;
    
    if (keyboard_check(ord("R"))) {
        if (keyboard_check(vk_left)) _angle += 3;
        if (keyboard_check(vk_right)) _angle -= 3;
        camera_set_view_angle(_cam, _angle);
    } else {
        var _dx = 0;
        var _dy = 0;
        if (keyboard_check(vk_right)) _dx += _spd;
        if (keyboard_check(vk_left)) _dx -= _spd;
        if (keyboard_check(vk_down)) _dy += _spd;
        if (keyboard_check(vk_up)) _dy -= _spd;
        
        if (_dx != 0 || _dy != 0) {
            _cx += lengthdir_x(_dx, _angle) + lengthdir_x(_dy, _angle - 90);
            _cy += lengthdir_y(_dx, _angle) + lengthdir_y(_dy, _angle - 90);
        }
        
        _cx = clamp(_cx, 0, max(0, room_width - camera_get_view_width(_cam)));
        _cy = clamp(_cy, 0, max(0, room_height - camera_get_view_height(_cam)));
        
        camera_set_view_pos(_cam, _cx, _cy);
        
        // Sync object position to center of camera for path tracking demo!
        x = _cx + camera_get_view_width(_cam) / 2;
        y = _cy + camera_get_view_height(_cam) / 2;
    }
}
