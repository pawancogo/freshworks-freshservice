import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { COLORS_AND_FONTS_PREFERENCES } from 'freshservice/constants/portal-designer/fonts';

export default class ColorsAndFontsComponent extends Component {
	color_and_font_preferences = COLORS_AND_FONTS_PREFERENCES;
	@service intl;
	@service('portal-builder') builder;
	model = this.args.model;

	@action
	onColorInput() {
		const dataKey = event.target.closest(".preferences-color-pill").id;
		const colorValue = event.target.value;
		this.setPreferenceinLivePreview(dataKey, colorValue);
	}
	@action
	onColorChange() {
		const dataKey = event.target.closest(".preferences-color-pill").id;
		const colorValue = event.target.value;
		this.builder.updatePreferences(dataKey, colorValue);
	}

	@action
	onFontChange(event, value) {
		const dataKey = event.target.closest(".preferences-font").id;
		this.builder.updatePreferences(dataKey, value);
	}

	setPreferenceinLivePreview(key, value) {
		this.builder.setCssVariable(key, value);
	}
}