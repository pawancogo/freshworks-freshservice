import { inject as service } from '@ember/service';
import { all } from 'ember-concurrency';
import { EP_STATUS } from 'freshservice/constants/admin/itom/escalation-policy';

import MainRoute from './main';
export default class EscalationPoliciesCloneRoute extends MainRoute {
	@service store;

	async model(params) {
		const escalationPolicyId = params.escalation_policy_id;
		const scheduleId = this.paramsFor('admin.itom.oncall-schedules.show').schedule_id;

		const [epModel, schedule] = await all([
			this.store.findRecord('escalation-policy', escalationPolicyId, {
				adapterOptions: { scheduleId },
				reload: true,
			}),
			...this.otherAssetList
		]);
		const clonedEpModel = await epModel.copy(true, {
			overwrite: {
				name: `Clone of ${epModel.name}`,
				schedule: schedule,
				shifts: epModel.shifts,
				status: EP_STATUS.ACTIVE
			},
		}).then(clonedEp => {
			clonedEp.escalationPolicyPaths?.forEach(ep => {
				ep._id = ep.id = null;
				ep.escalation_policy_path_notifiers?.forEach(epn => {
					epn.notifier && (epn.notifier.id = null);
				})
			});
			clonedEp.stakeholders.notifiers?.forEach(shn => {
				shn.id = null;
			})
			return clonedEp;
		});
		return clonedEpModel;
	}

}
