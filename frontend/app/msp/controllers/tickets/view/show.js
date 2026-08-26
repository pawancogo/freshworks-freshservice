import TicketsViewShowController from 'freshservice/controllers/tickets/view/show';

export default class MSPTicketsViewShowController extends TicketsViewShowController {
	/**
	 * Function: showEmptyStateOnLoad
	 * Condition to show empty states module
	 * If user has manage access for the module
	 * If user is in trial period
	 * If module has data loaded
	 */
	get showEmptyStateOnLoad() {
		return (
			this.currentUser.hasAbility('manage_tickets') &&
			this.emptyStateService.shouldShowEmptyStateInTickets &&
			!this.currentAccount.hasAllTicketsData &&
			!this.sampleDataLoaded
		);
	}
}
