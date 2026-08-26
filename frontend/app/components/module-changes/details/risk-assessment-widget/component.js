import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class ModuleChangesDetailsRiskAssessmentWidgetComponent extends Component {
	@tracked isComponentLoading = true;

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.changes.risk_assessment_widget;
	}

	get props() {
		return {
			changeId: this.args.model?.displayId,
		};
	}

	@action
	eventLifecycleCallback(message) {
		const action = message?.action;
		if (action === LIFECYCLE_EVENTS.componentMounted) {
			this.isComponentLoading = false;
		}
	}

	@action
	messageCallback(message) {
		if (message?.action === 'navigate' && message?.payload?.tab) {
			this.args.switchTab?.(message.payload.tab);
		}
	}
}
