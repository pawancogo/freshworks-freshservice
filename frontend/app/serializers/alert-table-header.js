import TableHeaderSerializer from 'freshservice/serializers/table-header';
import { inject as service } from '@ember/service';

export default class AlertTableHeaderSerializer extends TableHeaderSerializer {

	@service currentAccount;
	module = 'alert';

	normalizeResponse(...args) {
		let [,,payload] = args;
		if(!this.currentAccount.isMultiWorkspaceMode){
			payload.headers = payload.headers.filter(header => header.key !== 'workspace_id');
		}
		return super.normalizeResponse(...args, { module: this.module });
	}

	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}

	normalizeQueryResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeQueryResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}
}
