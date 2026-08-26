import { later } from '@ember/runloop';
import Service, { inject as service } from '@ember/service';
import window from 'ember-window-mock';
export default class TrialActivationService extends Service {

		@service intl;
		@service fetch;
		@service flashMessages;

		trialToTerminate(tryActivatePlan) {
				this.fetch.request(
						"trial-subscription/cancel",
						{
								method: 'PUT'
						}).then(() => {
						this.flashMessages.success(
								this.intl.t('thp_plan.terminate.toast_message', { plan: tryActivatePlan })
						);
						//reloading to load components that has dependency on checkCancelled()/checkExpired() in parent module
						later(() => {
								window.location.reload();
						}, 2000);
				}).catch(() => {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		}
}
