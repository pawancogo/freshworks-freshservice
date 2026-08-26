import { Hsluv } from 'hsluv/dist/hsluv.mjs';
import { htmlSafe, isHTMLSafe } from '@ember/template';

import {
	DEFAULT_COLOR_NAMES_HEX_MAP,
	STYLE_REGEX,
	STYLE_COLORS_REGEX,
	HTML_COLOR_ATTR_REGEX
} from 'freshservice/constants/common/colors';

function toHex(color) {
	if (color.startsWith('#')) return color;

	const rgba = color.substring(color.indexOf('(') + 1, color.indexOf(')')).split(',');

  let r = (+rgba[0]).toString(16),
      g = (+rgba[1]).toString(16),
      b = (+rgba[2]).toString(16),
			a = rgba[3] && Math.round(+rgba[3] * 255).toString(16) || '';

  if (r.length == 1)
    r = "0" + r;
  if (g.length == 1)
    g = "0" + g;
  if (b.length == 1)
    b = "0" + b;
	if (a.length == 1)
    a = "0" + a;

  return "#" + r + g + b + a;
}

function _fixHexColor(hex) {
  if (hex.length === 4) {
    return `#${hex[1]}${hex[1]}${hex[2]}${hex[2]}${hex[3]}${hex[3]}`;
  }
  return hex;
}

function _isValidHexColor(hex) {
  const hexLowerCase = hex.toLowerCase();
  return /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.test(hexLowerCase);
}

/**
 * @param { Color } backgroundColor in hex format
 * @param { Object } textColorsConfig - Optional configuration object
 * @returns Either Black or white based on
 */
function getTextColor(backgroundColor, textColorConfig = {}) {
  const defaultTextColorsConfig = {
    dark: '#0B0D11',
    light: '#fff'
  };
  if (!_isValidHexColor(backgroundColor)) {
    return defaultTextColorsConfig.light;
  }

  textColorConfig = {
    ...defaultTextColorsConfig,
    ...textColorConfig
  };
  const color = _fixHexColor(backgroundColor);
  const r = parseInt(color.substring(1, 3), 16);
  const g = parseInt(color.substring(3, 5), 16);
  const b = parseInt(color.substring(5, 7), 16);
  const brightness = (r * 299 + g * 587 + b * 114) / 1000;
  return brightness > 155 ? textColorConfig.dark : textColorConfig.light;
}

/**
 * Takes a rgb color and returns the LONG hex representation of it
 * - Supports `alpha` values as well
 * - Supports percentage representation of rgb values
 * @param { String} rgbColor
 * @returns String
 */
function _rgbToHex(rgbColor) {
	const rgba = rgbColor.substring(rgbColor.indexOf('(') + 1, rgbColor.indexOf(')')).split(',');
	const isPercentageRepresentation = rgba[0].endsWith('%');

	let hexColor = '#';
	for (let i = 0; i < rgba.length; i++) {
		let hexColorComponent;
		if (i === 3) {
			hexColorComponent = Math.round(+rgba[i] * 255).toString(16);
		} else {
			if (isPercentageRepresentation) {
				rgba[i] = Math.round(rgba[i].slice(0, -1) * 255/100);
			}
			hexColorComponent = (+rgba[i]).toString(16);
		}
		hexColor += hexColorComponent.length === 1 ? `0${hexColorComponent}`: hexColorComponent;
	}
	return hexColor;
}


/**
 * Takes a color and returns the hex representation of it
 * - Support Alpha values
 * - If hex is in short form, converts to long form and returns
 * @param {String} color - hex | rgb | color-name
 * @returns String
 */
function _getHexColor(color='') {
	color = color.toLowerCase();
	if (color.startsWith('#')) {
		if (color.length === 4 || color.length === 5) {
			color = "#" + [...color.slice(1)].map(colorComponent => colorComponent + colorComponent).join('');
		}
		return color;
	} else if (color.startsWith('rgb')) {
		return _rgbToHex(color);
	} else if (DEFAULT_COLOR_NAMES_HEX_MAP[color]) {
		return DEFAULT_COLOR_NAMES_HEX_MAP[color];
	}
	return color;
}

/**
 * Takes a hex color and return the color and alpha values of it
 * @param { String } color
 * @returns
 */
function _separateAlphaFromHex(color) {
	let alpha = '';
	if (color.length === 4 || color.length === 9) {
		const sliceValue = color.length === 4 ? -1 : -2;
		alpha = color.slice(sliceValue);
		color = color.slice(0, sliceValue);
	}
	return {
		color,
		alpha
	}
}

/**
 * Inverts the lightness of the passed color and returns the hex representation of it
 * @param { String } color hex color
 * @param { Object } hsluvModifier
 * @returns
 */
function _invertHexColor(color, hsluvModifier) {
	try {
		hsluvModifier.hex = color;
		hsluvModifier.hexToHsluv(color);
		hsluvModifier.hsluv_l = 100 - hsluvModifier.hsluv_l;
		hsluvModifier.hsluvToHex();

		return hsluvModifier.hex;
	} catch(e) {
		console.error('Error in _invertHexColor', e);
		return color;
	}
}

function getInvertedColor(color, hsluvModifier, colorsMap) {
	try {
		!hsluvModifier && (hsluvModifier = new Hsluv());
		!colorsMap && (colorsMap = {});

		const hexColor = _getHexColor(color).toUpperCase();
		const { color: colorValue, alpha = '' } = _separateAlphaFromHex(hexColor);
		let invertedColor;
		if (colorsMap[colorValue]) {
			invertedColor = colorsMap[colorValue];
		} else {
			invertedColor = _invertHexColor(colorValue, hsluvModifier).toUpperCase();
			colorsMap[colorValue] = invertedColor;
			colorsMap[invertedColor] = colorValue;
		}
		return `${invertedColor}${alpha}`;
	} catch (e) {
		console.error('Error in getInvertedColor', e);
		return color;
	}
}

/**
 * Takes a rich text and inverts the lightness of the colors used in style attribute
 * - Can pass optional hsluvModifier to avoid creating new instance of Hsluv
 * - Can pass optional colorsMap to avoid recomputing the inverted colors
 * @param { String | SafeString} richText
 * @param { Hsluv } hsluvModifier
 * @param { Object } colorsMap
 * @returns { String | SafeString }
 */
function invertColorsInText(richText = '', hsluvModifier, colorsMap) {
	try {
		const isSafeString = isHTMLSafe(richText);
		if (isSafeString) {
			richText = richText.toString();
		} else if (typeof richText !== 'string') {
			richText = '';
		}

		!hsluvModifier && (hsluvModifier = new Hsluv());
		!colorsMap && (colorsMap = {});

		const replaceColors = (styleContent) => styleContent.replace(STYLE_COLORS_REGEX, (color) => {
			return getInvertedColor(color, hsluvModifier, colorsMap);
		});

		richText = richText.replace(STYLE_REGEX, (match, quote, styleContent) => {
			return `style=${quote}${replaceColors(styleContent)}${quote}`;
		});

		richText = richText.replace(HTML_COLOR_ATTR_REGEX, (match, quote, colorValue) => {
			return `color=${quote}${getInvertedColor(colorValue, hsluvModifier, colorsMap)}${quote}`;
		});

		return isSafeString ? htmlSafe(richText) : richText;
	} catch (e) {
		console.error('Error in invertColorsInText', e);
		return richText;
	}
}

export {
	toHex,
  getTextColor,
	invertColorsInText,
	getInvertedColor
}
