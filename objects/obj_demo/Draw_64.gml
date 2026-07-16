/// @description Draw Demo UI
draw_set_halign(fa_left);
draw_set_valign(fa_top);

var _draw_text_shadow = function(_x, _y, _str) {
    draw_set_color(c_black);
    draw_text(_x + 2, _y + 2, _str);
    draw_set_color(c_white);
    draw_text(_x, _y, _str);
};

var _draw_button = function(_x, _y, _w, _h, _str) {
    draw_set_color(c_black);
    draw_set_alpha(0.7);
    draw_rectangle(_x, _y, _x + _w, _y + _h, false);
    draw_set_alpha(1.0);
    
    draw_set_color(c_white);
    draw_rectangle(_x, _y, _x + _w, _y + _h, true);
    
    // Draw Text Shadow
    draw_set_color(c_black);
    draw_text(_x + 10 + 2, _y + 10 + 2, _str);
    draw_set_color(c_white);
    draw_text(_x + 10, _y + 10, _str);
};

var _start_y = 50;

_draw_text_shadow(20, 20, "Logludo SDK Demo");

// Buttons
_draw_button(20, _start_y, 200, 40, "Send Progression");
var _btn2_y = _start_y + 60;
_draw_button(20, _btn2_y, 200, 40, "Send Error Event");
var _btn3_y = _start_y + 120;
_draw_button(20, _btn3_y, 200, 40, "Send Gameplay Event");
var _btn4_y = _start_y + 180;
_draw_button(20, _btn4_y, 200, 40, "Collect Apple (Agg)");
var _btn5_y = _start_y + 240;
_draw_button(20, _btn5_y, 200, 40, "Use Weapon (Freq)");
var _btn6_y = _start_y + 300;
_draw_button(20, _btn6_y, 200, 40, "Take Damage (Avg)");
var _btn7_y = _start_y + 360;
_draw_button(20, _btn7_y, 200, 40, "End Level (Pop)");

// Status Display
var _status_y = _btn7_y + 80;
if (variable_global_exists("logludo_sdk")) {
    // Draw a small subtle background for the text block
    draw_set_color(c_black);
    draw_set_alpha(0.6);
    draw_rectangle(15, _status_y - 5, 260, _status_y + 145, false);
    draw_set_alpha(1.0);

    var _queue_size = array_length(LOGLUDO.event_buffer);
    _draw_text_shadow(20, _status_y, "1) Packets in Queue: " + string(_queue_size));
    _draw_text_shadow(20, _status_y + 20, "2) Last Sent: " + last_send_time_string);
    _draw_text_shadow(20, _status_y + 40, "3) Status: " + send_status);
    
    var _time_left = max(0, 60 - floor((current_time - LOGLUDO.last_flush_time) / 1000));
    _draw_text_shadow(20, _status_y + 60, "4) Auto-Flush Timer: " + string(_time_left) + "s");
    
    var _apples = 0;
    if (variable_struct_exists(LOGLUDO._aggregates, "apples_eaten")) {
        _apples = LOGLUDO._aggregates.apples_eaten.value;
    }
    _draw_text_shadow(20, _status_y + 80, "5) Apples (sum): " + string(_apples));
    
    var _weapons = 0;
    if (variable_struct_exists(LOGLUDO._aggregates, "weapons_used")) {
        _weapons = array_length(variable_struct_get_names(LOGLUDO._aggregates.weapons_used.map));
    }
    _draw_text_shadow(20, _status_y + 100, "6) Weapons (freq): " + string(_weapons));
    
    var _dmg_count = 0;
    if (variable_struct_exists(LOGLUDO._aggregates, "damage_taken")) {
        _dmg_count = LOGLUDO._aggregates.damage_taken.count;
    }
    _draw_text_shadow(20, _status_y + 120, "7) Damage hits (avg): " + string(_dmg_count));
}

// Button Reset
var _reset_y = _status_y + 160;
_draw_button(20, _reset_y, 200, 40, "Reset Local Data");

// Flowing Stream (Right Side)
if (variable_global_exists("logludo_sdk")) {
    var _stream_x = 350;
    var _stream_y = 50;
    
    draw_set_color(c_black);
    draw_set_alpha(0.6);
    draw_rectangle(_stream_x - 5, _stream_y - 30, _stream_x + 225, _stream_y, false);
    draw_set_alpha(1.0);
    
    _draw_text_shadow(_stream_x, _stream_y - 25, "--- Packet Stream ---");
    
    for (var i = 0; i < array_length(LOGLUDO.event_buffer); i++) {
        var _packet = LOGLUDO.event_buffer[i];
        var _py = _stream_y + (i * 35);
        
        draw_set_color(c_black);
        draw_set_alpha(0.8);
        draw_rectangle(_stream_x, _py, _stream_x + 220, _py + 30, false);
        draw_set_alpha(1.0);
        
        draw_set_color(c_white);
        draw_rectangle(_stream_x, _py, _stream_x + 220, _py + 30, true);
        
        var _name = _packet.event_name;
        _draw_text_shadow(_stream_x + 10, _py + 5, string(_name));
    }
}


