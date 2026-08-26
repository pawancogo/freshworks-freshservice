import ApplicationSerializer from './application';

import { inject as service } from '@ember/service';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class BootstrapSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	@service currentAccount;

	attrs = {
		agents: {
			deserialize: 'records'
		},
		groups: {
			deserialize: 'records'
		}
	}

	normalizeFindRecordResponse(store, modelClass, payload, id, requestType) {
		payload = { bootstrap: { id: this.currentAccount.id, ...payload } };
		return super.normalizeFindRecordResponse(store, modelClass, payload, id, requestType);
	}
}
