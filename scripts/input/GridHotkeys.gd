extends RefCounted
class_name GridHotkeys
## AoE II–style grid hotkeys (QWERTY / ASDF G / ZXCVB + overflow).
## Slot order matches CommandPanel BUILD_BUTTONS and left→right production buttons.
## Avoids H (Town Bell) and digit keys (control groups).

const KEY_CHARS := [
	"Q", "W", "E", "R", "T",
	"A", "S", "D", "F", "G",
	"Z", "X", "C", "V", "B",
	"Y", "N", "U", "M",
]

const KEYCODES := [
	KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T,
	KEY_A, KEY_S, KEY_D, KEY_F, KEY_G,
	KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B,
	KEY_Y, KEY_N, KEY_U, KEY_M,
]


static func slot_for_keycode(code: int) -> int:
	for i in KEYCODES.size():
		if int(KEYCODES[i]) == code:
			return i
	return -1


static func label_for_slot(slot: int) -> String:
	if slot < 0 or slot >= KEY_CHARS.size():
		return ""
	return KEY_CHARS[slot]


static func annotate(base_text: String, slot: int) -> String:
	var letter := label_for_slot(slot)
	if letter == "":
		return base_text
	# Keep multi-line labels; put hotkey first so clip_text keeps it visible.
	var lines := base_text.split("\n")
	if lines.is_empty():
		return "[%s]" % letter
	var first: String = lines[0]
	# Already annotated.
	if first.begins_with("[%s]" % letter):
		return base_text
	lines[0] = "[%s] %s" % [letter, first]
	return "\n".join(lines)


static func is_grid_keycode(code: int) -> bool:
	return slot_for_keycode(code) >= 0
