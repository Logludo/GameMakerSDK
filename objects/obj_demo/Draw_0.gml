/// @description Draw in Room (World Space)

// Draw dragging line
if (is_dragging) {
    draw_set_color(c_fuchsia);
    draw_line_width(drag_start_x, drag_start_y, mouse_x, mouse_y, 2);
    draw_circle(drag_start_x, drag_start_y, 4, false);
    draw_set_color(c_white);
}
