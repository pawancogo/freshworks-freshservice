import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		payload = {
			itil_attachment: payload
		};
		return this._super(store, primaryModelClass, payload, id, requestType);
	},
});
