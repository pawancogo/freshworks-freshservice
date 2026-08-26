import { inject as service } from '@ember/service';
import { all } from 'ember-concurrency';

import MainRoute from './main';

export default class EscalationPoliciesShowRoute extends MainRoute {

	@service store;

	async model(params) {
		const escalationPolicyId = params.escalation_policy_id;
		const scheduleId = this.paramsFor('admin.itom.oncall-schedules.show').schedule_id;
		const [model] = await all([
			this.store.findRecord('escalation-policy', escalationPolicyId, {
				adapterOptions: { scheduleId },
				reload: true,
			}),
			...this.otherAssetList
		]);
		return model;
	}

}
