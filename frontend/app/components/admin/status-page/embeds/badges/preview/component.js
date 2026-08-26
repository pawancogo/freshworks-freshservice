import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { BADGE_STYLES, BADGE_DEFAULT_ROUNDED_VALUE } from 'freshservice/constants/admin/status-page/embeds/badge';
import { EMBED_TYPES } from 'freshservice/constants/admin/status-page/embeds';

export default class AdminStatusPageEmbedsBadgePreviewComponent extends Component {
	@reads('args.model') badgeModel;
	@reads('args.model.settings') badgeSettings;
	@reads('args.model.settings.text_color') textColor;
	@reads('args.model.settings.text_bg_color') textBgColor;
	@reads('args.model.settings.timestamp_color') timestampColor;
	@reads('args.model.settings.rounded') rounded;
	@reads('args.model.settings.text') text;
	@reads('args.model.settings.status_label') statusLabel;
	@reads('args.model.settings.display_timestamp') displayTimestamp;
	@reads('args.model.logo.canonicalUrl') canonicalUrl;

	embedTypes = EMBED_TYPES;
	badgeStyles = BADGE_STYLES;
	cssKeys = ['text_color', 'text_bg_color', 'timestamp_color', 'rounded'];

	getCssVariableName(key) {
		return `--freshstatus-embeds-${key.replaceAll('_', '-')}`;
	}

	applyStyles(element) {
		this.cssKeys.forEach((key) => {
			let keyValue = this.badgeSettings[key];
			if (key === 'rounded' && this.badgeModel.style === this.badgeStyles.HIGHLIGHTED) {
				const statusValue = element.querySelector('.status-value');
				keyValue = keyValue ? BADGE_DEFAULT_ROUNDED_VALUE : 0;
				!this.statusLabel
					? statusValue.style.setProperty('border-radius', keyValue)
					: statusValue.style.removeProperty('border-radius');
			}
			element.style?.setProperty(this.getCssVariableName(key), keyValue);
		});
	}

	@action
	insertStyles(element) {
		this.applyStyles(element);
	}

	@action
	updateStyles(element) {
		this.applyStyles(element);
	}
}
