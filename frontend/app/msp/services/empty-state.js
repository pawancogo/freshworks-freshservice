import EmptyStateService from 'freshservice/services/empty-state';

export default class MSPEmptyStateService extends EmptyStateService {
	/* 
		Once CPR modules are enabled for MSP we have to overridde @getter{shouldShowEmptyState}
		and use that for check in the respective controllers and remove this method
	*/
	get shouldShowEmptyStateInTickets() {
		return (
			this.currentAccount.NARegionSignup &&
			this.currentAccount.subscription.account_in_trail
		);
	}
}
