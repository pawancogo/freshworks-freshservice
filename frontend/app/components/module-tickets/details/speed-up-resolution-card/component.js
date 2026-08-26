import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

export default class ModuleTicketsDetailsSpeedUpResolutionCardComponent extends Component {
	@service router;
	@service('details-pane-manager') detailsPaneManager;

	/** Props */
	displayId = this.args.displayId;
	resolvedTicketsCount = this.args.resolvedTicketsCount;
	resolvedChangesCount = this.args.resolvedChangesCount;

	reactComponentMap = REACT_COMPONENTS_MAP.ticketDetails.speedUpResolutionCard;

	get reactCardProps() {
		return {
			similarTicketsCount: this.resolvedTicketsCount,
			relatedChangesCount: this.resolvedChangesCount,
			onOpenSlider: this.openCopilotSlider,
			onLaunchSimilarTickets: this.transitionToSimilarTickets,
			onLaunchRelatedChanges: this.transitionToRelatedChanges,
		};
	}

	@action
	openCopilotSlider() {
		this.detailsPaneManager.openCopilotSidebar();
	}

	@action
	transitionToSimilarTickets() {
		this.router.transitionTo(this.router.currentRoute?.name, this.displayId, {
			queryParams: { current_tab: 'related_tickets', similar_tickets_tab: 'resolved' },
		});
	}

	@action
	transitionToRelatedChanges() {
		this.router.transitionTo(this.router.currentRoute?.name, this.displayId, {
			queryParams: { current_tab: 'associations' },
		});
	}

	@action
	eventLifecycleCallback() { }
}
