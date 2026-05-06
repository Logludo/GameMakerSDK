/// @description Insert description here
// You can write your code in this editor
LOGLUDO.send_event("session_start", {
	item_type: "gold_coin",
	amount: 10,
	room_name: room_get_name(room)
});