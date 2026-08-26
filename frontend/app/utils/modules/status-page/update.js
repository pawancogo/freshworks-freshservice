/**
 * This method is used to get lighten color of the given color code
 * @param {String} color
 * @param {Number} opacity
 */

function getContrastingBackgroundWithOpacity(color, opacity) {
	// Append opacity as an 8-digit hex (convert opacity to 2-digit hex)
	const alpha = Math.round(opacity * 255)
		.toString(16)
		.padStart(2, '0');
	return `${color}${alpha}`;
}

export { getContrastingBackgroundWithOpacity };
