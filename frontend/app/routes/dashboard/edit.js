// import Route from '@ember/routing/route';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';

import DashboardTask from 'freshservice/Class/DashboardPoller';

// TODO: Access based edit system
export default class DashboardEditRoute extends DashboardTask {
	@service store;
	@service dashboard;
	@service currentAccount;
	@service pageNavValidation;
	@service intl;
	@service flashMessages;

	notToPollWidgetData = true;

	beforeUnloadListener = (event) => {
		if (this.pageNavValidation.get('isModelDirty')) {
			// Cancel the event
			event.preventDefault();
			// Chrome requires returnValue to be set
			event.returnValue = '';
		}
		return true;
	}

	model({ dashboard_id }) {
		let dashboardModel = this.store.findRecord('dashboard', dashboard_id, {reload: true, adapterOptions: {
				defaultDashboard: (dashboard_id === 'default')
			}
		}).then((currentDashboard) => {

			if(this.dashboard.canEditDashboard(currentDashboard)) {
				return currentDashboard;
			}
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			this.transitionTo('dashboard.index');
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.transitionTo('dashboard.index')
		});

		return dashboardModel;
	}

	afterModel(dashboard) {
		this.startPollingWidgetData(dashboard)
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
				currModel.widgets.toArray().forEach(item => {
					item?.configData.rollbackAttributes();
					item?.rollbackAttributes()
				});
			}

			return true;
		} else {
			return true;
		}
	}
}
