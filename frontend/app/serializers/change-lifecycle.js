import ApplicationSerializer from './application';

export default class ChangeLifecycleSerializer extends ApplicationSerializer {
	normalizeFindRecordResponse(store, primaryModelClass, payload) {
		payload.change_lifecycle = { ...payload.state_flow };
		delete payload.state_flow;
		return super.normalizeFindRecordResponse(...arguments);
	}
}