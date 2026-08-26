import { inject as service } from '@ember/service';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { InvalidError } from '@ember-data/adapter/error';

import AuthResponseHandlerAdapter from './auth-response-handler';
import { getActualDisruptionId } from 'freshservice/utils/status-page';

export default class StatusDisruptionAdapter extends AuthResponseHandlerAdapter {
	@service flashMessages;
	@service intl;
	@service currentAccount;

	getURI(snapshot, id) {
		const { page_id, channel_name, channel_id } = snapshot.adapterOptions;
		const channelName = channel_name || this.channelName;
		const reqURI = `${this.host}/${channelName}/${channel_id}/status-pages/${page_id}/${this.pathForType()}`;
		return  id ? `${reqURI}/${getActualDisruptionId(id)}` : reqURI;
	}

	urlForCreateRecord(modelName, snapshot) {
		return this.getURI(snapshot);
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		return this.getURI(snapshot, id);
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		return this.getURI(snapshot, id);
	}

	urlForFindRecord(id, modelName, snapshot) {
		return this.getURI(snapshot, id);
	}
	
	urlForQuery(query) {
		const { channel_name, channel_id } = query.adapterOptions;
		const channelName = channel_name || this.channelName;
		delete query.adapterOptions;
		return `${this.host}/${channelName}/${channel_id}/status-pages/${this.pathForType()}`;
	}

	handleResponse(status) {
		if (status === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.404.resource'));
			return new InvalidError([{ code: status }]);
		}
		return super.handleResponse(...arguments, { isRedirectRequired: false });
	}
}
