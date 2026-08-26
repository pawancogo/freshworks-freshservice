import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { InvalidError } from '@ember-data/adapter/error';

export default class PortalVersion extends ApplicationAdapter {
	@service flashMessages;

	pathForType() {
		return 'portal-versions'
	}

	urlForQueryRecord() {
		return `${this.host}/portal-versions/draft`
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		let adapterOptions = snapshot.adapterOptions;
		return adapterOptions ? `${this.host}/portal-versions/${id}?portal_id=${adapterOptions.portal_id}` : `${this.host}/portal-versions`;
	}

	handleResponse(status, headers, payload, /*requestData*/) {

		// Do not call clearMessages() for 2xx — every designer load hits this adapter
		// and would wipe unrelated toasts. Only clear immediately before we show
		// this adapter’s own error flash, so we don’t stack old errors with a new one.

		if (status === HTTP_STATUS_CODES.UnprocessableEntity) { //422
			//dont need flash notification, modal pop-up is there to display error
			if (payload.api_v1_deprecated) return new InvalidError([payload]);
			if (payload.message) {
				this.flashMessages.clearMessages();
				this.flashMessages.danger(payload.message);
			}
			return new InvalidError([payload]);
		}

		if (status === HTTP_STATUS_CODES.Forbidden) { //403
			this.flashMessages.clearMessages();
			if(payload.message){
				if(payload.code === 'require_feature')
					this.router.transitionTo('dashboard.index');
				this.flashMessages.danger(payload.message)
			}else{
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
			}
			return new InvalidError([payload]);
		}

		return super.handleResponse(...arguments);

	}
}
