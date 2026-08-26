import { module, test } from 'qunit';
import { htmlSafe } from '@ember/template';

import {
	invertColorsInText,
	getInvertedColor
} from 'freshservice/utils/color-utils';
import {
	LIGHT_THEME_CONTENT_SHORT,
	EXPECTED_DARK_THEME_CONTENT_SHORT
} from 'freshservice/tests/constants/rich-text-editor';

module('Unit | Utility | color-utils', function () {
	test('invertColorsInText method works', function (assert) {
		assert.equal(invertColorsInText(LIGHT_THEME_CONTENT_SHORT), EXPECTED_DARK_THEME_CONTENT_SHORT, 'Light Content is inverted to Dark Content');
		assert.equal(invertColorsInText(htmlSafe(LIGHT_THEME_CONTENT_SHORT)).toString(), EXPECTED_DARK_THEME_CONTENT_SHORT, 'Method works when htmlSafe string is passed');
		assert.equal(invertColorsInText(null), '', 'Method works for invalid input');
		assert.equal(invertColorsInText(LIGHT_THEME_CONTENT_SHORT, {}), LIGHT_THEME_CONTENT_SHORT, 'Passed argument is passed when error happens in the method');
	});

	test('invertColorsInText inverts HTML color attributes', function (assert) {
		assert.equal(
			invertColorsInText('<font style="font-size:11pt" color="#000000">text</font>'),
			'<font style="font-size:11pt" color="#FFFFFF">text</font>',
			'Inverts color attribute on font tag'
		);
		assert.equal(
			invertColorsInText('<div style="color: #FFFFFF;"><font color="#000000">text</font></div>'),
			'<div style="color: #000000;"><font color="#FFFFFF">text</font></div>',
			'Inverts both style color and font color attribute'
		);
		assert.equal(
			invertColorsInText('<div style="color: #000000;">no font tag</div>'),
			'<div style="color: #FFFFFF;">no font tag</div>',
			'Still works when no color attribute is present'
		);
	});

	test('invertColorsInText does not mutate non-legacy color-like attributes', function (assert) {
		assert.equal(
			invertColorsInText('<span data-color="#000000" style="color:#000000" color="#000000">text</span>'),
			'<span data-color="#000000" style="color:#FFFFFF" color="#FFFFFF">text</span>',
			'Preserves data-color while inverting style color and legacy color attribute'
		);
	});

	test('getInvertedColor method works', function (assert) {
		assert.equal(getInvertedColor('#111'), '#F0F0F0', 'getInvertedColor works for shorthand hex color');
		assert.equal(getInvertedColor('rgb(255,255,255)'), '#000000', 'getInvertedColor works for rgb color');
		assert.equal(getInvertedColor('rgba(0,0,0,0.5)'), '#FFFFFF80', 'getInvertedColor works for rgb alpha color');
	});
});
