const keyStrokes = {
	BACKSPACE  : 8,
	ENTER      : 13,
	TAB        : 9,
	SHIFT      : 16,
	CTRL       : 17,
	ALT        : 18,
	PAUSE      : 19,
	CAPS_LOCK  : 20,
	ESCAPE     : 27,
	SPACE      : 32,
	PAGE_UP    : 33,
	PAGE_DOWN  : 34,
	END        : 35,
	HOME       : 36,
	LEFT_ARROW : 37,
	UP_ARROW   : 38,
	RIGHT_ARROW: 39,
	DOWN_ARROW : 40,
	INSERT     : 45,
	DELETE     : 46,
	DOT 			 : 190,
	BACKQUOTE  : 192,
	META_LEFT  : 91,
	META_RIGHT : 93
};

keyStrokes.MODIFIER_KEYS = [
	keyStrokes.SHIFT,
	keyStrokes.CTRL,
	keyStrokes.ALT,
	keyStrokes.META_LEFT,
	keyStrokes.META_RIGHT
];

keyStrokes.DIRECTIONAL_KEYS = [
	keyStrokes.UP_ARROW,
	keyStrokes.DOWN_ARROW,
	keyStrokes.LEFT_ARROW,
	keyStrokes.RIGHT_ARROW
];

keyStrokes.IGNORE_LIST = [
	...keyStrokes.DIRECTIONAL_KEYS,
	...keyStrokes.MODIFIER_KEYS,
	keyStrokes.ENTER,
	keyStrokes.TAB
];

keyStrokes.isVoiceOverCombo = (e) => {
	let key = e.which || e.keyCode;
	if(key === keyStrokes.SPACE && e.altKey && e.ctrlKey) return true;
	return false;
}

export default keyStrokes;
