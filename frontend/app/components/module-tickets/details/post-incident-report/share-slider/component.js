import Component from '@glimmer/component';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
export default class PostIncidentReportShareSliderComponent extends Component {
	@service flashMessages;
	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.postIncidentReport.shareSlider;
	}

	get props() {
		return {
			ticketId: this.args.ticketModel.id,
			postIncidentReportId: this.args.model.id,
			workspaceId: this.args.model.workspaceId,
			onOpenChange: (message) => {
				if (message && message.type && message.text) {
					this.flashMessages[message.type](message.text);
				}
				this.args.setShareSliderOpen(false);
			},
			open: this.args.isOpenSlider,
		};
	}

	@action
	eventLifecycleCallback() {}
}
