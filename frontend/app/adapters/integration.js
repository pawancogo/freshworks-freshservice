import AmsAdminAdapter from './ams-admin-adapter';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { InvalidError } from '@ember-data/adapter/error';
import { ITILDESK_AMS_NAMESPACE, MODULES } from 'freshservice/constants/ams/common';

export default class AlertIntegrationAdapter extends AmsAdminAdapter {

	@service intl;
	@service flashMessages;

	getModuleName(snapshot) {
		const assetMappingSettings = snapshot.attributes().assetMappingSettings;
		if(assetMappingSettings?.module_name === 'services') {
			delete assetMappingSettings.module_name;
			return 'services';
		}
	}

	urlForQuery(query) {
		if(query.module_name === MODULES.SERVICES) {
			const moduleName = query.module_name;
			const entityId = query.entity_id;
			delete query.module_name;
			if (entityId) {
				delete query.entity_id;
				return `${this.baseHost}/${ITILDESK_AMS_NAMESPACE}/${moduleName}/${entityId}/integrations`;
			}
			return `${this.host}/${moduleName}/integrations`;
		}
		return super.urlForQuery(...arguments);
	}

	urlForCreateRecord(_modelName, snapshot) {
		const moduleName = this.getModuleName(snapshot);
		if(moduleName) {
			return `${this.host}/${moduleName}/integrations`;
		}
		return super.urlForCreateRecord(...arguments)
	}

	urlForUpdateRecord(id, _modelName, snapshot) {
		const moduleName = this.getModuleName(snapshot);
		if(moduleName) {
			return `${this.host}/${moduleName}/integrations/${id}`;
		}
		return super.urlForUpdateRecord(...arguments)
	}

	handleResponse(status, headers, payload, /*requestData*/) {
		if (status >= HTTP_STATUS_CODES.InternalServerError) {         // > 500
			run.next(() => {
				this.flashMessages.clearMessages();
				let serviceUnavailableErrorText = this.intl.t('fs.errors.service_unavailable');
				this.flashMessages.danger(serviceUnavailableErrorText, { timeout: 20 * 1000 });
			});
			return new InvalidError([{ code: payload.code }]);
		} else if (status === HTTP_STATUS_CODES.NotFound) {           // 404
			openUrl('404.html');
		} else if (status === HTTP_STATUS_CODES.UnprocessableEntity) { // 422
			return new InvalidError([{ code: payload.code }]);         // will be handled in the component
		} else {
			return super.handleResponse(...arguments);
		}
	}

}
