import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

const NEW_DASHBOARD_VISIBILITY = "3";
export default class DashboardNewRoute extends Route {
	@service store;
	@service intl;
	@service dashboard;
	@service currentAccount;
	@service pageNavValidation;
	@service intl;
	@service flashMessages;

	beforeUnloadListener = (event) => {
		if (this.pageNavValidation.get('isModelDirty')) {
			// Cancel the event
			event.preventDefault();
			// Chrome requires returnValue to be set
			event.returnValue = '';
		}
		return true;
	}

	beforeModel() {
		if(!this.dashboard.canCreateDashboard()) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			this.transitionTo('dashboard');
		}
	}

	model() {
		return this.store.createRecord('dashboard', {
			name: this.intl.t('fs.dashboard.team_dashboard.new.new_dashboard'),
			visibility: NEW_DASHBOARD_VISIBILITY
		});
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		this.pageNavValidation.currentInstance = model;
	}

	activate() {
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	deactivate() {
		window.removeEventListener('beforeunload', this.beforeUnloadListener);
		this.pageNavValidation.currentInstance = null;
	}

	@action
	willTransition(transition) {
		if (this.pageNavValidation.get('isModelDirty')) {
			let hasUserCancelled = !confirm(
				this.intl.t("fs.dashboard.edit.leave_dashboard_msg")
			);
			if (hasUserCancelled) {
				transition.abort();

				// This is helps to retain the URL state
				if (window.history) {
					window.history.forward();
				}
			} else {
				let currModel = this.controller.get('model');
				currModel.rollbackAttributes();
			}

			return true;
		} else {
			return true;
		}
	}
}
