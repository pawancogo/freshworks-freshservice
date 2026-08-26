import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { alias } from 'macro-decorators';
import { BADGE_STYLES, TILE_STYLES } from 'freshservice/constants/admin/status-page/embeds/badge';

/**
 * This component is used to render the new/edit form of badge embed
 */
export default class AdminStatusPageEmbedsBadgeFormComponent extends Component {
	badgeStyles = BADGE_STYLES;

	@alias('args.model.settings.tile_format') tileFormat;
	@alias('args.schema.fieldOptions.config') styleFieldsSchema;
	@alias('args.model.settings.display_timestamp') displayTimestamp;

	@service intl;

	get isLogoWithTextSelected() {
		return this.tileFormat === TILE_STYLES.LOGO_WITH_TEXT;
	}
}
