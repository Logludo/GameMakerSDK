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
draw_text(30, _btn3_y + 10, "Send Custom Event");

// Status Display
var _status_y = _btn3_y + 80;
if (variable_global_exists("logludo_sdk")) {
    var _queue_size = array_length(LOGLUDO.event_buffer);
    draw_text(20, _status_y, "1) Packets in Queue: " + string(_queue_size));
    draw_text(20, _status_y + 20, "2) Last Sent: " + last_send_time_string);
    draw_text(20, _status_y + 40, "3) Status: " + send_status);
    
    var _time_left = max(0, 60 - floor((current_time - LOGLUDO.last_flush_time) / 1000));
    draw_text(20, _status_y + 60, "4) Auto-Flush Timer: " + string(_time_left) + "s");
}

// Button Reset
var _reset_y = _status_y + 100;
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
