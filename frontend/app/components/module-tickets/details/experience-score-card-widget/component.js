import Component from '@glimmer/component';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { EXPERIENCE_SCORE_CARD, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

export default class ModuleTicketsDetailsExperienceScoreCardWidgetComponent extends Component {
	get experienceScoreCardWidgetId() {
		return WIDGET_ID_BY_NAME[EXPERIENCE_SCORE_CARD];
	}

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.experienceScoreCardWidget;
	}

	get props() {
		const model = this.args.model;
		if (!model) {
			return {};
		}
		return {
			entityId: model.id,
		};
	}
}
