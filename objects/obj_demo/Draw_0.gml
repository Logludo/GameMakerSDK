/// @description Draw Demo UI
draw_set_color(c_white);
draw_set_halign(fa_left);
draw_set_valign(fa_top);

var _start_y = 50;

draw_text(20, 20, "Logludo SDK Demo");

// Button 1: Progression Event
draw_rectangle(20, _start_y, 220, _start_y + 40, true);
draw_text(30, _start_y + 10, "Send Progression");

// Button 2: Error Event
var _btn2_y = _start_y + 60;
draw_rectangle(20, _btn2_y, 220, _btn2_y + 40, true);
draw_text(30, _btn2_y + 10, "Send Error Event");

// Button 3: Custom Event
var _btn3_y = _start_y + 120;
draw_rectangle(20, _btn3_y, 220, _btn3_y + 40, true);
draw_text(30, _btn3_y + 10, "Send Gameplay Event");

// Button 4: Collect Apple (Aggregate)
var _btn4_y = _start_y + 180;
draw_rectangle(20, _btn4_y, 220, _btn4_y + 40, true);
draw_text(30, _btn4_y + 10, "Collect Apple (Agg)");

// Button 5: Use Weapon (Frequency)
var _btn5_y = _start_y + 240;
draw_rectangle(20, _btn5_y, 220, _btn5_y + 40, true);
draw_text(30, _btn5_y + 10, "Use Weapon (Freq)");

// Button 6: Take Damage (Average)
var _btn6_y = _start_y + 300;
draw_rectangle(20, _btn6_y, 220, _btn6_y + 40, true);
draw_text(30, _btn6_y + 10, "Take Damage (Avg)");

// Button 7: End Level (Pop)
var _btn7_y = _start_y + 360;
draw_rectangle(20, _btn7_y, 220, _btn7_y + 40, true);
draw_text(30, _btn7_y + 10, "End Level (Pop)");

// Status Display
var _status_y = _btn7_y + 80;
if (variable_global_exists("logludo_sdk")) {
    var _queue_size = array_length(LOGLUDO.event_buffer);
    draw_text(20, _status_y, "1) Packets in Queue: " + string(_queue_size));
    draw_text(20, _status_y + 20, "2) Last Sent: " + last_send_time_string);
    draw_text(20, _status_y + 40, "3) Status: " + send_status);
    
    var _time_left = max(0, 60 - floor((current_time - LOGLUDO.last_flush_time) / 1000));
    draw_text(20, _status_y + 60, "4) Auto-Flush Timer: " + string(_time_left) + "s");
    
    // Show current aggregate count if exists
    var _apples = 0;
    if (variable_struct_exists(LOGLUDO._aggregates, "apples_eaten")) {
        _apples = LOGLUDO._aggregates.apples_eaten.value;
    }
    draw_text(20, _status_y + 80, "5) Apples (sum): " + string(_apples));
    
    var _weapons = 0;
    if (variable_struct_exists(LOGLUDO._aggregates, "weapons_used")) {
        _weapons = array_length(variable_struct_get_names(LOGLUDO._aggregates.weapons_used.map));
    }
    draw_text(20, _status_y + 100, "6) Weapons (freq): " + string(_weapons));
    
    var _dmg_count = 0;
    if (variable_struct_exists(LOGLUDO._aggregates, "damage_taken")) {
        _dmg_count = LOGLUDO._aggregates.damage_taken.count;
    }
    draw_text(20, _status_y + 120, "7) Damage hits (avg): " + string(_dmg_count));
}

// Button Reset
var _reset_y = _status_y + 160;
draw_rectangle(20, _reset_y, 220, _reset_y + 40, true);
draw_text(30, _reset_y + 10, "Reset Local Data");

// Flowing Stream (Right Side)
if (variable_global_exists("logludo_sdk")) {
    var _stream_x = 350;
    var _stream_y = 50;
    draw_text(_stream_x, _stream_y - 25, "--- Packet Stream ---");
    
    for (var i = 0; i < array_length(LOGLUDO.event_buffer); i++) {
        var _packet = LOGLUDO.event_buffer[i];
        var _py = _stream_y + (i * 35);
        
        draw_set_color(c_dkgray);
        draw_rectangle(_stream_x, _py, _stream_x + 220, _py + 30, false);
        draw_set_color(c_white);
        draw_rectangle(_stream_x, _py, _stream_x + 220, _py + 30, true);
        
        var _name = _packet.event_name;
        draw_text(_stream_x + 10, _py + 5, string(_name));
    }
}

// Draw dragging line
if (is_dragging) {
    draw_set_color(c_fuchsia);
    draw_line_width(drag_start_x, drag_start_y, mouse_x, mouse_y, 2);
    draw_circle(drag_start_x, drag_start_y, 4, false);
    draw_set_color(c_white);
}
