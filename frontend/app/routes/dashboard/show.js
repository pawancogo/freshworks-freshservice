import DashboardPoller from 'freshservice/Class/DashboardPoller';
import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { loc } from '@ember/string';


export default class DashboardShowRoute extends DashboardPoller {
	@service store;
	@service currentAccount;
	@service currentUser;
	@service dashboard;
	@service intl;
	@service flashMessages;
	@service qualtrics;

	@storageFor("dashboard") localStore;
	lastVisitedKey = loc('%@_%@_lastVisited', [this.currentAccount.id, this.currentUser.userId]);

	beforeModel(transition) {
		if(transition.to.params.dashboard_id !== 'default' && !this.currentAccount.hasFeature('team_dashboard')) {
			transition.abort();
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			this.transitionTo('dashboard.show', 'default');
		}

	}

	model({ dashboard_id }) {
		let opts = {
			reload: true,
			includeId: (dashboard_id !== 'default'),
			adapterOptions: {
				defaultDashboard: (dashboard_id === 'default')
			}
		};

		return this.store.findRecord('dashboard', dashboard_id, opts)
		.catch(() => {
			this.error = true;

			if(dashboard_id !== 'default') {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
				this.transitionTo('dashboard.show', 'default');
			}
			else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		});
	}

	afterModel(model) {
		super.afterModel(model);
		if(model) {
			this.localStore.set(this.lastVisitedKey, model.isShared ? model.id : 'default');
		}
		this.qualtrics.show();
	}
}
