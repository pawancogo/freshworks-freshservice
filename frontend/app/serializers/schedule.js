import ApplicationSerializer from './application';
import { getViewPayload } from 'freshservice/utils/schedule';
import { inject as service } from '@ember/service';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class ScheduleSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	@service currentAccount;

	attrs = {
		shifts : {
			deserialize: 'records'
		},
		escalationPolicies : {
			deserialize: 'records'
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		let record = snapshot.record;
		if(snapshot?.adapterOptions?.mode === 'edit') {
            json = getViewPayload(json, record);
		}
		return json;
	}

	normalizeResponse(store, primaryModelClass, payload) {
		if(payload.schedule) {
			if(payload.schedule.shifts) {
				payload.schedule.shifts.forEach(shift => {
					shift.rosters.forEach((roster) => {
						roster.members.forEach((member) => {
							member.user.id = member.user.product_user_id;
						});
					})
				});
			} else if(payload.schedule.shifts == null) {
				//Since from BE shifts are coming as null for saving edit schedule, deleting the shifts key to ensure it does not affect the ember model
				delete payload.schedule.shifts;
			}
		}
		return super.normalizeResponse(...arguments);
	}
}
