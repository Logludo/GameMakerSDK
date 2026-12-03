/// @description Handle Drag Release
if (is_dragging) {
    is_dragging = false;
    var _mx = mouse_x;
    var _my = mouse_y;
    
    // Check if it was just a click (distance is very small)
    if (point_distance(drag_start_x, drag_start_y, _mx, _my) < 5) {
        LOGLUDO.send_event("progression", {
            action: "spatial_click",
            x: drag_start_x,
            y: drag_start_y,
            track_id: id,
            scenelytics: {
                type: "point",
                pointType: "x",
                color: "red"
            }
        });
    } else {
        // It was a drag, send an arrow!
        LOGLUDO.send_event("progression", {
            action: "spatial_drag",
            x: drag_start_x,
            y: drag_start_y,
            endX: _mx,
            endY: _my,
            track_id: id,
            scenelytics: {
                type: "arrow",
                color: "purple"
            }
        });
    }
}
