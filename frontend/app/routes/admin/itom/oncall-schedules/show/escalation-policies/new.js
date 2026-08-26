import { inject as service } from '@ember/service';
import { all } from 'ember-concurrency';

import { EP_STATUS } from 'freshservice/constants/admin/itom/escalation-policy';

import MainRoute from './main';

export default class EscalationPoliciesNewRoute extends MainRoute {
	@service store;

	async model() {
		const [schedule] = await all([
			...this.otherAssetList
		]);
		const epNewModel = this.store.createRecord('escalation-policy', { schedule: schedule, status: EP_STATUS.ACTIVE });
		epNewModel.conditions.createFragment();
		epNewModel.escalationPolicyPaths.createFragment({ level: 1, position: 1 });
		return epNewModel;
	}

}
