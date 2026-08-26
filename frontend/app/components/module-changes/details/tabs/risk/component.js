import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class ModuleChangesDetailsTabsRiskComponent extends Component {
	@tracked isComponentLoading = true;

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.changes.risk_tab;
	}

	get props() {
		const parent = this.args.parentModel;
		return {
			changeId: parent?.displayId,
			workspaceId: parent?.workspaceId,
		};
	}

	@action
	eventLifecycleCallback(message) {
		const action = message?.action;
		if (action === LIFECYCLE_EVENTS.componentMounted) {
			this.isComponentLoading = false;
		}
	}
}
