import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { Hsluv } from 'hsluv/dist/hsluv.mjs';

import { invertColorsInText, getInvertedColor } from 'freshservice/utils/color-utils';
import { RICH_TEXT_EDITOR_COLORS_MAP, OLD_RICH_TEXT_EDITOR_COLORS_MAP } from 'freshservice/constants/common/colors'

const THEME_PREFERENCE_UPDATED_EVENT = 'FS::ThemePreferenceUpdated';

export default class CurrentThemeService extends Service {
	@service currentUser;
	@service currentAccount;

	@tracked selectedTheme;

	colorsItsInvertedMap;
	hslModifier;

	getSelectedTheme() {
		return this.currentUser.userData?.preferences?.theme_preference || 'light';
	}

	setSelectedTheme() {
		this.selectedTheme = this.getSelectedTheme();
	}

	/**
	 * Sets the colorsItsInvertedMap with the colors and inverted colors of
	 * RICH_TEXT_EDITOR_COLORS_MAP and OLD_RICH_TEXT_EDITOR_COLORS_MAP
	 */
	setInitialColorsItsInvertedMap(){
		this.colorsItsInvertedMap = { ...RICH_TEXT_EDITOR_COLORS_MAP, ...OLD_RICH_TEXT_EDITOR_COLORS_MAP };
		for (const color in this.colorsItsInvertedMap) {
			this.colorsItsInvertedMap[this.colorsItsInvertedMap[color]] = color;
		}
	}

	/**
	 * Adds listeners for theme preference update and system theme change
	 */
	addThemeUpdateListeners() {
		document.addEventListener(THEME_PREFERENCE_UPDATED_EVENT, this.setSelectedTheme.bind(this));
		window.matchMedia?.('(prefers-color-scheme: dark)').addEventListener('change', this.setSelectedTheme.bind(this));
	}

	/**
	 * Removes listeners for theme preference update and system theme change
	 */
	removeThemeUpdateListeners() {
		document.removeEventListener(THEME_PREFERENCE_UPDATED_EVENT, this.setSelectedTheme.bind(this));
		window.matchMedia?.('(prefers-color-scheme: dark)').removeEventListener('change', this.setSelectedTheme.bind(this));
	}

	constructor() {
		super(...arguments);
		this.setSelectedTheme();
		this.hslModifier = new Hsluv();
		this.addThemeUpdateListeners();
		this.setInitialColorsItsInvertedMap();
	}

	get isDarkTheme() {
		return this.selectedTheme === 'dark' ||
			(this.selectedTheme === 'system' && window.matchMedia?.('(prefers-color-scheme: dark)').matches);
	}

	/**
	 * Use this method while showing the light theme content in different themes
	 * Returns Themed content when lightTheme content is passed
	 * 	- Returns the content as such if theme is light
	 * 	- Returns the inverted colors content if theme is dark
	 * @param { string | safeString } content
	 * @returns string | safeString
	 */
	getThemedContent(content) {
		return this.isDarkTheme ? invertColorsInText(content, this.hslModifier, this.colorsItsInvertedMap) : content;
	}

	/**
	 * Use this method while setting the themed content to a model property
	 * Returns light content when themed content is passed.
	 * 	- Returns the content as such if theme is light
	 * 	- Returns the inverted colors content if theme is dark
	 * @param { string | safeString } content
	 * @returns string | safeString
	 */
	getLightThemeContent(content) {
		return this.isDarkTheme ? invertColorsInText(content, this.hslModifier, this.colorsItsInvertedMap) : content;
	}

	getThemeColor(color) {
		return this.isDarkTheme ? getInvertedColor(color, this.hslModifier, this.colorsItsInvertedMap) : color;
	}

	willDestroy() {
		super.willDestroy?.(...arguments);
		this.removeThemeUpdateListeners();
	}
}
