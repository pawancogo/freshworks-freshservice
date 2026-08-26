import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { loc } from '@ember/string';

export default class DashboardIndexRoute extends Route {
	@service store;
	@service dashboard;
	@service currentAccount;
	@service currentUser;

	@storageFor('dashboard') localStore;

	legacyStoreKey = loc('dashboard_key_%@_%@', [this.currentAccount.id, this.currentUser.userId]);
	lastVisitedKey = loc('%@_%@_lastVisited', [this.currentAccount.id, this.currentUser.userId]);

	constructor() {
		super(...arguments);
	}

	beforeModel() {
		// NOTE: For retaining the preference from legacy to ember
		// TODO: Remove legacy store check while removing the `ember_dashboard` ERM Flag
		let legacyStoreId = localStorage.getItem(this.legacyStoreKey);
		let lastVisited = this.localStore.get(this.lastVisitedKey);

		localStorage.removeItem(this.legacyStoreKey);
		this.transitionTo('dashboard.show', legacyStoreId || lastVisited || 'default');
	}
}
