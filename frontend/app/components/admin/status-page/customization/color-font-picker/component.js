import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { alias } from 'macro-decorators';
import { PAGE_BRANDING_CONTENT, PAGE_FONTS, SYSTEM_FONT_STACK_LABEL, SYSTEM_FONT_STACK_VALUE } from 'freshservice/constants/admin/status-page/customization/page-branding';

export default class AdminStatusColorFontPickerComponent extends Component {
	pageBrandingContent = PAGE_BRANDING_CONTENT;
	fonts = PAGE_FONTS;

	@alias('args.model.settings.brand_identity') brandIdentity;

	get formScope() {
		return {
			showErrorMessage: this.args.fieldActions?.showErrorMessage
		};
	}

	@action
	getFontValue(font) {
		return font === SYSTEM_FONT_STACK_LABEL ? SYSTEM_FONT_STACK_VALUE : font;
	}

	@action
	onChange(key, event) {
		const colorValue = event.target?.value || event;
		set(this, 'brandIdentity.' + key, colorValue);
	}

	@action
	onInput(key, event) {
		const colorValue = event.target.value;
		set(this, 'brandIdentity.' + key, colorValue);
	}
}
