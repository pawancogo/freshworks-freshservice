import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { createAllShiftModel } from 'freshservice/utils/modules/oncall-schedule/common';
export default class OncallScheduleRoute extends Route {

	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service router;
	@service store; // Used in createAllShiftModel

	beforeModel(transition) {
		const canAccess = this.currentAccount.hasFeature('oncall_scheduling') && this.currentUser.hasAbility('view_schedules')
		if (!canAccess) {
			transition.abort();
			this.router.transitionTo('dashboard.index');
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		}
		createAllShiftModel.call(this)
	}
}
