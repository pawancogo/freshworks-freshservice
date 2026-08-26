/* eslint-disable no-process-exit */
/* eslint-disable no-console */

//ADD the folder path to the SOURCE_DIRS_TO_PROCESS array to extend the process to other folders
const SOURCE_DIRS_TO_PROCESS = ['frontend/public/assets/inline-svg'];
const STAGED_SVG_FILES = process.argv.slice(2);
const STAGED_EMBER_INLINE_SVG_FILES = STAGED_SVG_FILES.filter((filepath) => SOURCE_DIRS_TO_PROCESS.some((el) => filepath.includes(el)));
if (!STAGED_EMBER_INLINE_SVG_FILES.length) {
	process.exit(0);
}

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');
const { getHexColor, getCSSVariableColorType, getSVGColorVariable } = require('./utils/colors');
process.chdir(path.join(__dirname, '../../'));
const newDirName = path.join(__dirname, '../../');

// Read the _palette.scss file
const paletteFilePath = path.resolve(newDirName, 'frontend/app/styles/base/colors/_palette.scss');  // Replace with actual path to the file
const paletteFileContent = fs.readFileSync(paletteFilePath, 'utf8');

// Extract variable-color mappings from the _palette.scss file
let scssVariableMapping = {};
let colorToCSSVariableMapping = {};
paletteFileContent.replace(/\$(\w+):\s*(#[a-f0-9]{3,6});/gi, (_, variable, color) => {
	color = getHexColor(color);
	scssVariableMapping[variable] = color.toUpperCase();
});

// Read the _base.scss file
const baseFilePath = path.resolve(newDirName, 'frontend/app/styles/base/colors/common/light/_base.scss');  // Replace with actual path to the file
const baseFileContent = fs.readFileSync(baseFilePath, 'utf8');

let cssVariableMappings = {};
baseFileContent.replace(/(--[a-z-]+):\s*#\{\$([a-z0-9-]+)\};/gi, (_, cssVariable, scssVariable) => {
	const color = scssVariableMapping[scssVariable];
	if (color  && ['icon', 'text', 'fill'].includes(getCSSVariableColorType(cssVariable))) {
		if (!cssVariableMappings[color]) {
			cssVariableMappings[color] = [];
		}
		cssVariableMappings[color].push(cssVariable);
	}
});

for (const color in cssVariableMappings) {
	const preferredVariable = getSVGColorVariable(cssVariableMappings[color]);
	if (preferredVariable) {
			colorToCSSVariableMapping[color] = `var(${preferredVariable})`;
	}
}

STAGED_EMBER_INLINE_SVG_FILES.forEach((filepath) => {

	// Read the SVG file
	let svgFilePath = path.resolve(newDirName, filepath);  // Replace with actual path to the file
	let svgFileContent = fs.readFileSync(svgFilePath, 'utf8');

	// Replace hexadecimal colors with CSS variables
	svgFileContent = svgFileContent.replace(/(#(?:[a-f0-9]{8}|[a-f0-9]{6}|[a-f0-9]{3,4}))|(rgba?\s*\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})(?:\s*,\s*(0|1|0?\.\d+))?\s*\))|((?:aqua|black|blueviolet|blue|fuchsia|gray|grey|green|lime|maroon|navy|olive|purple|red|silver|teal|white|yellow|aliceblue|antiquewhite|aquamarine|azure|beige|bisque|blanchedalmond|brown|burlywood|cadetblue|chartreuse|chocolate|coral|cornflowerblue|cornsilk|crimson|cyan|darkblue|darkcyan|darkgoldenrod|darkgray|darkgreen|darkgrey|darkkhaki|darkmagenta|darkolivegreen|darkorange|darkorchid|darkred|darksalmon|darkseagreen|darkslateblue|darkslategray|darkslategrey|darkturquoise|darkviolet|deeppink|deepskyblue|dimgray|dimgrey|dodgerblue|firebrick|floralwhite|forestgreen|gainsboro|ghostwhite|gold|goldenrod|greenyellow|honeydew|hotpink|indianred|indigo|ivory|khaki|lavender|lavenderblush|lawngreen|lemonchiffon|lightblue|lightcoral|lightcyan|lightgoldenrodyellow|lightgray|lightgreen|lightgrey|lightpink|lightsalmon|lightseagreen|lightskyblue|lightslategray|lightslategrey|lightsteelblue|lightyellow|limegreen|linen|magenta|mediumaquamarine|mediumblue|mediumorchid|mediumpurple|mediumseagreen|mediumslateblue|mediumspringgreen|mediumturquoise|mediumvioletred|midnightblue|mintcream|mistyrose|moccasin|navajowhite|oldlace|olivedrab|orangered|orchid|palegoldenrod|palegreen|paleturquoise|palevioletred|papayawhip|peachpuff|peru|pink|plum|powderblue|rebeccapurple|rosybrown|royalblue|saddlebrown|salmon|sandybrown|seagreen|seashell|sienna|skyblue|slateblue|slategray|slategrey|snow|springgreen|steelblue|tan|thistle|tomato|turquoise|violet|wheat|whitesmoke|yellowgreen))/gi, (color) => {
		color = getHexColor(color);
		const cssVariable = colorToCSSVariableMapping[color.toUpperCase()];
		return cssVariable ? cssVariable : color;
	});

	// Write the content back to the SVG file
	fs.writeFileSync(svgFilePath, svgFileContent);
});
execSync('git add ' + STAGED_EMBER_INLINE_SVG_FILES.toString().replace(/,/g, ' '));
