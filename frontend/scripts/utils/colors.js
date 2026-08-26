/**
 * An object map that defines the default color names and their corresponding hexadecimal values.
 * Each key is a color name and the value is the color's hexadecimal value.
 * This map is used throughout the application to ensure consistent color usage.
 *
 * @type {Object.<string, string>}
 * @const
 */
const DEFAULT_COLOR_NAMES_HEX_MAP = {
	"aliceblue": "#F0F8FF",
	"antiquewhite": "#FAEBD7",
	"aqua": "#00FFFF",
	"aquamarine": "#7FFFD4",
	"azure": "#F0FFFF",
	"beige": "#F5F5DC",
	"bisque": "#FFE4C4",
	"black": "#000000",
	"blanchedalmond": "#FFEBCD",
	"blue": "#0000FF",
	"blueviolet": "#8A2BE2",
	"brown": "#A52A2A",
	"burlywood": "#DEB887",
	"cadetblue": "#5F9EA0",
	"chartreuse": "#7FFF00",
	"chocolate": "#D2691E",
	"coral": "#FF7F50",
	"cornflowerblue": "#6495ED",
	"cornsilk": "#FFF8DC",
	"crimson": "#DC143C",
	"cyan": "#00FFFF",
	"darkblue": "#00008B",
	"darkcyan": "#008B8B",
	"darkgoldenrod": "#B8860B",
	"darkgray": "#A9A9A9",
	"darkgreen": "#006400",
	"darkkhaki": "#BDB76B",
	"darkmagenta": "#8B008B",
	"darkolivegreen": "#556B2F",
	"darkorange": "#FF8C00",
	"darkorchid": "#9932CC",
	"darkred": "#8B0000",
	"darksalmon": "#E9967A",
	"darkseagreen": "#8FBC8F",
	"darkslateblue": "#483D8B",
	"darkslategray": "#2F4F4F",
	"darkturquoise": "#00CED1",
	"darkviolet": "#9400D3",
	"deeppink": "#FF1493",
	"deepskyblue": "#00BFFF",
	"dimgray": "#696969",
	"dodgerblue": "#1E90FF",
	"firebrick": "#B22222",
	"floralwhite": "#FFFAF0",
	"forestgreen": "#228B22",
	"fuchsia": "#FF00FF",
	"gainsboro": "#DCDCDC",
	"ghostwhite": "#F8F8FF",
	"gold": "#FFD700",
	"goldenrod": "#DAA520",
	"gray": "#808080",
	"green": "#008000",
	"greenyellow": "#ADFF2F",
	"honeydew": "#F0FFF0",
	"hotpink": "#FF69B4",
	"indianred": "#CD5C5C",
	"indigo": "#4B0082",
	"ivory": "#FFFFF0",
	"khaki": "#F0E68C",
	"lavender": "#E6E6FA",
	"lavenderblush": "#FFF0F5",
	"lawngreen": "#7CFC00",
	"lemonchiffon": "#FFFACD",
	"lightblue": "#ADD8E6",
	"lightcoral": "#F08080",
	"lightcyan": "#E0FFFF",
	"lightgoldenrodyellow": "#FAFAD2",
	"lightgray": "#D3D3D3",
	"lightgreen": "#90EE90",
	"lightpink": "#FFB6C1",
	"lightsalmon": "#FFA07A",
	"lightseagreen": "#20B2AA",
	"lightskyblue": "#87CEFA",
	"lightslategray": "#778899",
	"lightsteelblue": "#B0C4DE",
	"lightyellow": "#FFFFE0",
	"lime": "#00FF00",
	"limegreen": "#32CD32",
	"linen": "#FAF0E6",
	"magenta": "#FF00FF",
	"maroon": "#800000",
	"mediumaquamarine": "#66CDAA",
	"mediumblue": "#0000CD",
	"mediumorchid": "#BA55D3",
	"mediumpurple": "#9370DB",
	"mediumseagreen": "#3CB371",
	"mediumslateblue": "#7B68EE",
	"mediumspringgreen": "#00FA9A",
	"mediumturquoise": "#48D1CC",
	"mediumvioletred": "#C71585",
	"midnightblue": "#191970",
	"mintcream": "#F5FFFA",
	"mistyrose": "#FFE4E1",
	"moccasin": "#FFE4B5",
	"navajowhite": "#FFDEAD",
	"navy": "#000080",
	"oldlace": "#FDF5E6",
	"olive": "#808000",
	"olivedrab": "#6B8E23",
	"orange": "#FFA500",
	"orangered": "#FF4500",
	"orchid": "#DA70D6",
	"palegoldenrod": "#EEE8AA",
	"palegreen": "#98FB98",
	"paleturquoise": "#AFEEEE",
	"palevioletred": "#DB7093",
	"papayawhip": "#FFEFD5",
	"peachpuff": "#FFDAB9",
	"peru": "#CD853F",
	"pink": "#FFC0CB",
	"plum": "#DDA0DD",
	"powderblue": "#B0E0E6",
	"purple": "#800080",
	"red": "#FF0000",
	"rosybrown": "#BC8F8F",
	"royalblue": "#4169E1",
	"saddlebrown": "#8B4513",
	"salmon": "#FA8072",
	"sandybrown": "#F4A460",
	"seagreen": "#2E8B57",
	"seashell": "#FFF5EE",
	"sienna": "#A0522D",
	"silver": "#C0C0C0",
	"skyblue": "#87CEEB",
	"slateblue": "#6A5ACD",
	"slategray": "#708090",
	"snow": "#FFFAFA",
	"springgreen": "#00FF7F",
	"steelblue": "#4682B4",
	"tan": "#D2B48C",
	"teal": "#008080",
	"thistle": "#D8BFD8",
	"tomato": "#FF6347",
	"turquoise": "#40E0D0",
	"violet": "#EE82EE",
	"wheat": "#F5DEB3",
	"white": "#FFFFFF",
	"whitesmoke": "#F5F5F5",
	"yellow": "#FFFF00",
	"yellowgreen": "#9ACD32"
};

/**
 * Converts an RGB(A) color string to a hexadecimal color string.
 * Supports both percentage and decimal representations of RGB(A) values.
 *
 * @param {string} rgbColor - The RGB(A) color string in the format `rgb(r, g, b)` or `rgba(r, g, b, a)`.
 *                            RGB values can be integers (0-255) or percentages (0-100%).
 *                            Alpha value (if present) can be decimal (0-1) or percentage (0-100%).
 * @returns {string} The hexadecimal color string. If the input is RGBA, it returns the 8-character hex code (with alpha).
 *                   For example: "#RRGGBB" or "#RRGGBBAA".
 *
 * @example
 * _rgbToHex("rgb(255, 0, 0)") // returns "#ff0000"
 * _rgbToHex("rgba(255, 0, 0, 0.5)") // returns "#ff000080"
 * _rgbToHex("rgba(100%, 0%, 0%, 50%)") // returns "#ff000080"
 */
function _rgbToHex(rgbColor) {
	const rgba = rgbColor.substring(rgbColor.indexOf('(') + 1, rgbColor.indexOf(')')).split(',');
	const isPercentageRepresentation = rgba[0].endsWith('%');
	const isAlphaPercentageRepresentation = rgba[3] && rgba[3].endsWith('%');

	const hexColor = rgba.map((value, i) => {
		let num;
		if (i === 3) { // Alpha channel
			num = isAlphaPercentageRepresentation
				? Math.round(value.slice(0, -1) / 100 * 255)
				: Math.round(+value * 255);
		} else { // RGB channels
			num = isPercentageRepresentation
				? Math.round(value.slice(0, -1) * 255 / 100)
				: +value;
		}
		return num.toString(16).padStart(2, '0');
	}).join('');

	return `#${hexColor}`;
}

/**
 * Converts a given color string to its full hexadecimal representation.
 * Handles colors in shorthand hex format (e.g., "#abc"), RGB(A) format (e.g., "rgb(255, 0, 0)"),
 * or standard named colors (e.g., "red"). If the input is already a full hex code, it returns it as is.
 *
 * @param {string} [color=''] - The color string in any of the following formats:
 *                              - Hexadecimal (e.g., "#abc", "#aabbcc", "#abcd", "#aabbccdd")
 *                              - RGB(A) (e.g., "rgb(255, 0, 0)", "rgba(255, 0, 0, 0.5)")
 *                              - Named color (e.g., "red", "blue", "green")
 * @returns {string} The full hexadecimal color string (e.g., "#aabbcc", "#aabbccdd").
 *                   If the input is a recognized color name, it returns the corresponding hex code.
 *                   If the input is already in hex format or cannot be parsed, it returns the input.
 *
 * @example
 * getHexColor("#abc") // returns "#aabbcc"
 * getHexColor("rgb(255, 0, 0)") // returns "#ff0000"
 * getHexColor("red") // returns "#ff0000"
 * getHexColor("#f00") // returns "#ff0000"
 * getHexColor("#f0a5") // returns "#ff00aa55"
 */
function getHexColor(color = '') {
	if (color.startsWith('#')) {
		if (color.length === 4 || color.length === 5) {
			color = "#" + [...color.slice(1)].map(colorComponent => colorComponent + colorComponent).join('');
		}
		return color;
	} else if (color.startsWith('rgb')) {
		return _rgbToHex(color);
	} if (DEFAULT_COLOR_NAMES_HEX_MAP[color]) {
		return DEFAULT_COLOR_NAMES_HEX_MAP[color];
	}
	return color;
}
// Priority map for SVG color variables, where lower values indicate higher priority
const _SVG_COLOR_VARIABLE_PRIORITY_MAP = {
	'icon': 0,
	'text': 1,
	'fill': 2
}

const getCSSVariableColorType = (variable) => {
	const variableType = variable.split("-").filter(str => str.length)[1];
	return variableType;
}

function getSVGColorVariable(variables) {
	let preferredVariable, preferredVariableTypePriority;
	for (const variable of variables) {
		const variableType = getCSSVariableColorType(variable);
		const variablePriority = _SVG_COLOR_VARIABLE_PRIORITY_MAP[variableType];

		if (!preferredVariable || variablePriority < preferredVariableTypePriority) {
			preferredVariable = variable;
			preferredVariableTypePriority = variablePriority;
		}
	}
	return preferredVariable;
}

// Why do we need to duplicate getHexColor and _rgbToHex? - color-utils.js relies on node_modules dependencies that are not available in the frontend/scripts folder, and modifying the compiler configuration to include them would be complex.
// eslint-disable-next-line
module.exports = {
	getHexColor,
	getSVGColorVariable,
	getCSSVariableColorType
}
