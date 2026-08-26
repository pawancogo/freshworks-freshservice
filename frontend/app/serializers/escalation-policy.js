import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class OnCallEscalationPolicySerializer extends ApplicationSerializer.extend( EmbeddedRecordsMixin ) {

	serializeAttribute(/** arguments */) {
		super.serializeAttribute(...arguments, true);
	}

	normalizeResponse(store, ModelClass, payload) {
		let { escalation_policy } = payload;
		if (escalation_policy) {
			escalation_policy.escalation_policy_paths.forEach((path) => {
				path._id = path.id;
			});
		}
		return super.normalizeResponse(...arguments);
	}


	serialize(snapshot) {
		const json = super.serialize(...arguments);
		json.escalation_policy_paths.forEach((path) => {
			path._id && (path.id = path._id);
			delete path._id;
		});
		/**
		 * Sort the escalation path by level
		 */
		const sortedEpPath = json.escalation_policy_paths.sort( (a, b) => a.level - b.level);
		json.escalation_policy_paths = sortedEpPath;
		
		if(snapshot.record.isNew) {
			delete json.rank;
		}
		return json;
	}
}
