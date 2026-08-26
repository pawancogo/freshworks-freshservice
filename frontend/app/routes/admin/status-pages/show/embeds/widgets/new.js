import Route from '@ember/routing/route';
import {
	WIDGET_STYLES,
	WIDGET_POSITIONS,
	WIDGET_DEFAULT_COLORS
} from 'freshservice/constants/admin/status-page/embeds/widgets';

export default class StatusPagesShowEmbedsWidgetsNew extends Route {
	
	model() {
		const statusPageModel = this.modelFor('admin.status-pages.show');
		const widgetModel =  this.store.createRecord('status-page/widget', {
			style: WIDGET_STYLES.BANNER,
			settings: {
				position: WIDGET_POSITIONS.TOP,
				incident_text_color: WIDGET_DEFAULT_COLORS.TEXT_COLOR,
				incident_bg_color: WIDGET_DEFAULT_COLORS.INCIDENT_BG_COLOR,
				maintenance_text_color: WIDGET_DEFAULT_COLORS.TEXT_COLOR,
				maintenance_bg_color: WIDGET_DEFAULT_COLORS.MAINTENANCE_BG_COLOR,
			}
		});
		return {
			widgetModel,
			statusPageModel
		}
	}
}
