import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

export default class ModuleTicketsDetailsRelatedTicketsOpenCopilotSidebarCardComponent extends Component {
	@service('details-pane-manager') detailsPaneManager;

	reactComponentMap = REACT_COMPONENTS_MAP.ticketDetails.openCopilotSidebarCard;

	get reactProps() {
		return {
			onOpenSlider: this.openCopilotSlider,
		};
	}

	@action
	openCopilotSlider() {
		this.detailsPaneManager.openCopilotSidebar();
	}

	@action
	eventLifecycleCallback() {}
}
