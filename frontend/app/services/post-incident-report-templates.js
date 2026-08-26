import Service, { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { jsonStringify, getFromStorage } from 'freshservice/utils/common';

export default class PostIncidentReportTemplatesService extends Service {
	@service currentUser;
	@service currentAccount;
	@service store;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;

	// PIR template module storages
	@storageFor('sessions/post-incident-report-templates')
	pirTemplateSessionStorage;

	/**
	 * template title key, getter/setter
	 */
	templateTitleKey = `pirTemplateTitle::${this.ACC_ID}::${this.USER_ID}`;

	/**
	 * template type key, getter/setter
	 */
	templateTypeKey = `pirTemplateType::${this.ACC_ID}::${this.USER_ID}`;

	// from SS
	get templateTitle() {
		return getFromStorage(
			this.pirTemplateSessionStorage,
			this.templateTitleKey,
			{}
		);
	}

	set templateTitle(_value) {
		const value = jsonStringify(_value);

		this.pirTemplateSessionStorage.set(this.templateTitleKey, value);
	}

	removeTitle() {
		this.pirTemplateSessionStorage.removeItem(this.templateTitleKey);
	}

	get templateType() {
		return getFromStorage(this.pirTemplateSessionStorage, this.templateTypeKey, {
			create: false,
			upload: false,
		});
	}

	set templateType(_value) {
		const value = jsonStringify(_value);
		this.pirTemplateSessionStorage.set(this.templateTypeKey, value);
	}

	removeUploadFromTemplateType() {
		let templateType = this.templateType;
		delete templateType.upload;
		this.pirTemplateSessionStorage.set(this.templateTypeKey, JSON.stringify(templateType));
	}

	removeTemplateType() {
		this.pirTemplateSessionStorage.removeItem(this.templateTypeKey);
}
}
