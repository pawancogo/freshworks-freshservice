import { isVisible } from 'ember-cli-page-object';
import { EXPERIENCE_SCORE_CARD, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

const experienceScoreCardWidgetId = WIDGET_ID_BY_NAME[EXPERIENCE_SCORE_CARD];

export default {
	experienceScoreCardIcon: {
		scope: `[data-test-id="widget-sidebar-icon-${experienceScoreCardWidgetId}"]`,
		isVisible: isVisible(),
	},
};
