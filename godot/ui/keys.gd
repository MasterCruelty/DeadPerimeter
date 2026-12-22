class_name Keys
## Key events as the React build read them (e.key: the letter printed on
## the key, so Y and A are where the player's layout has them). On a
## layout without Latin letters the position of the key counts instead.


static func code(k: InputEventKey) -> Key:
	if k.keycode > 0x24F and not (k.keycode & KEY_SPECIAL):
		return k.physical_keycode
	return k.keycode


## 0-8 for the digits 1-9 (top row, keypad, or the top row of a layout
## that prints other characters there), else -1.
static func digit(k: InputEventKey) -> int:
	var c := code(k)
	if c >= KEY_1 and c <= KEY_9:
		return c - KEY_1
	if c >= KEY_KP_1 and c <= KEY_KP_9:
		return c - KEY_KP_1
	if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9 and k.unicode > 127:
		return k.physical_keycode - KEY_1
	return -1
