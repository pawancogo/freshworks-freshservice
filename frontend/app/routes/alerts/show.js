import Route from "@ember/routing/route";
import { run } from '@ember/runloop';
import { inject as service } from "@ember/service";
import { all } from 'ember-concurrency';
import { openUrl } from "freshservice/utils/common";
import { setModuleTab } from 'freshservice/utils/set-module-tab';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class ShowRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service("alerts") alertsService;
	@service agentsGroups;
	@service store;

	beforeModel(transition) {
		if (!this.alertsService.canViewAlerts) {
			this.flashMessages.danger(this.intl.t("fs.errors.generic_error"));

			// TODO: Replace following with `this.replaceWith()` method later
			transition.abort();
			run.later(() => openUrl("dashboard"), 1000);
		}
		// Ember to ember transition set module tab
		// Handled for ember dashboard to ember list page redirection
		if(transition?.from !== null || window.selected_tab?.length === 0) {
			setModuleTab(transition.targetName);
		}
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	async model({ alert_id }) {
		let handleError = (e) => {
			if (e.errors && e.errors[0].status == HTTP_STATUS_CODES.InternalServerError) {
				this.flashMessages.danger(
					this.intl.t("fs.errors.service_unavailable", { timeout: 20 * 1000 })
				);
			} else if (e.errors && e.errors[0].status == HTTP_STATUS_CODES.NotFound) {
				this.flashMessages.danger(
					this.intl.t('fs.errors.generic_error'), { timeout: 10 * 1000 }
				);
				this.transitionTo('alerts.index');
			} else if(e.errors && e.errors[0].status == HTTP_STATUS_CODES.Forbidden) {
				this.flashMessages.danger(
					this.intl.t('fs.errors.not_allowed'), { timeout: 10 * 1000 }
				);
				this.transitionTo('alerts.index');
			} else {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			}
			return {};
		};

		const [alert] = await all([
			this.store.findRecord('alert', alert_id, { reload: true }),
			this.agentsGroups.taskInstance,
		]).catch(handleError);

		return alert;
	}
}
