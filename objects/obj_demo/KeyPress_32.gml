/// @description Insert description here
// You can write your code in this editor
LOGLUDO.send_event("progression_event", {
        progression_type: "level",
        progression_id: "world_1_boss",
        status: "complete",
        score: irandom_range(1000, 5000)
    });