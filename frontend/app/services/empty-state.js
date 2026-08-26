import Service, { inject as service } from '@ember/service';

export default class EmptyStateService extends Service {
	@service fetch;
	@service currentAccount;

	async loadSampleData(module) {
		return new Promise((resolve, reject) => {
			const requestURL = 'load-sample-data';
			const options = { 
				method: 'POST',
				body: {
					modules: [module]
				}
			};
			this.fetch.request(requestURL, options)
			.then(resolve)
			.catch(reject);
		});
	}

	get shouldShowEmptyState() {
		return this.currentAccount.NARegionSignup &&
		this.currentAccount.subscription.account_in_trail &&
		this.currentAccount.isSingleWsMode
	}
}
