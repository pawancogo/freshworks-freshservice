import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { DEVOPS_APPS } from 'freshservice/constants/devops';

export default class Credential extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	processCredentialPayload(json) {
		let additionalFields = {};
		if(json.app_name === DEVOPS_APPS.GITHUB || json.app_name === DEVOPS_APPS.AZURE) {
			additionalFields.personal_access_token = json.personal_access_token
		} else if(json.app_name === DEVOPS_APPS.JIRA) {
			additionalFields.username = json.username;
			additionalFields.password = json.password;
		}
		return {
			active: true,
			credential_data: {
				credentials: {
					app_name: json.app_name,
					grant_type: 1,
					req_type: 1,
					...additionalFields
				}
			},
			credential_type: json.credential_type,
			name: json.name
		}
	}
	serialize() {
		let json = super.serialize(...arguments);
		json = this.processCredentialPayload(json);
		return json;
	}
	normalizeResponse(store, ModelClass, payload, id, requestName) {
		let credentialData = payload.credential;
		let appName = credentialData.credential_data.app_name;
		credentialData = {
			...credentialData,
			app_name: appName,
			credential_type: credentialData.credential_type_id
		}
		if(appName === DEVOPS_APPS.GITHUB || appName === DEVOPS_APPS.AZURE) {
			credentialData.personal_access_token = credentialData.credential_data.personal_access_token;
		} else if(appName === DEVOPS_APPS.JIRA) {
			credentialData.username = credentialData.credential_data.username;
			credentialData.password = credentialData.credential_data.password;
		}
		payload.credential = credentialData;
		return super.normalizeResponse(store, ModelClass, payload, id, requestName)
	}
}

