import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	serialize(object, request) {
		let json = ApplicationSerializer.prototype.serialize.apply(this, arguments);
		if (request.params.policy_id) {
			json.escalation_policy.shift_ids = object.shift_ids;
		}
		return json;
	},
});
