import Route from '@ember/routing/route';
import { BADGE_STYLES, BADGE_DEFAULT_COLORS } from 'freshservice/constants/admin/status-page/embeds/badge';

export default class StatusPagesShowEmbedsBadgesNew extends Route {
	model() {
		const statusPageModel = this.modelFor('admin.status-pages.show');
		const badgeModel = this.store.createRecord('status-page/badge', {
			style: BADGE_STYLES.COMPACT,
			settings: {
				text_color: BADGE_DEFAULT_COLORS.TEXT_COLOR,
			}
		});
		return {
			badgeModel,
			statusPageModel
		}
	}
}
