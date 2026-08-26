import { later } from '@ember/runloop';
import Service, { inject as service } from '@ember/service';
import {PLAN_NAMES_ID} from "freshservice/constants/admin/explore-plan";
import window from 'ember-window-mock';
export default class TrialActivationService extends Service {

		@service intl;
		@service fetch;
		@service flashMessages;

		trialToActivate(tryActivatePlan) {
				let params = { "trial_plan": PLAN_NAMES_ID[PLAN_NAMES_ID[tryActivatePlan]].id };
				let options = {
						method: 'POST',
						body: params
				};
				this.fetch.request(
						"trial-subscription",
						options).then(() => {
						this.flashMessages.success(
								this.intl.t('thp_plan.activate.toast_message', { plan: tryActivatePlan })
						);
						//reloading to load components that has dependency on trialPlanStatus() in parent module
						later(() => {
								window.location.reload();
						}, 2000);
				}).catch(() => {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		}
}
