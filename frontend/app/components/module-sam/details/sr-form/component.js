import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { NEW_SOFTWARE_FORM_FIELDS } from 'freshservice/constants/sam/application-fields';
import { validator, buildValidations } from 'ember-cp-validations';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { camelize } from '@ember/string';
import { URL_REGEX } from 'freshservice/constants/app-constants';

const FIELD_TYPES_TO_VALIDATE = ["number-field", "url-field"];

const APPLICATION_SR_VALIDATORS = {
	'number-field': validator('number', {
		allowBlank: true,
		allowString: true,
		gte: -999999999,
		lte: 999999999
	}),
	'url-field': validator('format', {
		messageKey: 'fs.validation.invalid_url_format',
		allowBlank: true,
		type: 'url',
		regex: URL_REGEX
	}),
	'checkbox-field': validator('inclusion', {
		messageKey: 'fs.validation.required',
		allowBlank: false,
		in: [true]
	}),
	'default': validator('presence', {
		messageKey: 'fs.validation.required',
		presence: true,
		ignoreBlank: true
	})
};

export default class SaasActions extends Component {

	@service store;
	@service fetch;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service intl;

	@tracked srFields = [];
	@tracked modelSR = null;
	@tracked model = null
	@tracked toggleModal = false;
	@tracked serviceRequestTriggered = false;
	@tracked saasSrResponse = null;
	@tracked selectedUsers;

	applicationNameFieldKey = `cf_application_name_${this.currentAccount.id}`;
	sam = this.args.model.sam;


	statusPollingInterval=  5000;

	constructor() {
		super(...arguments);
		this.modelSR = this.store.createRecord('applicationSr', {customField: {[this.applicationNameFieldKey]: this.sam.name}});
		this.prepareFormFieldsAndValidations();
	}

	get submitText() {
		if(this.serviceRequestTriggered){
			return this.intl.t('fs.common.done');
		}else{
			return this.srFields.length == 0 ? this.intl.t('fs.applications.detail.saas_actions.create_service_item') : this.intl.t('fs.applications.detail.saas_actions.raise_service_request');
		}
	}

	get srStatus() {
		return this.serviceRequestTriggered ? (this.saasSrResponse ? this.saasSrResponse.status : 'in_progress') : null;
	}

	get showSrForm() {
		return this.srFields.length > 0 && !this.serviceRequestTriggered;
	}

	get showServiceItemForm() {
		return this.srFields.length == 0;
	}

	get modalTitle() {
		return this.serviceRequestTriggered ? this.intl.t('fs.applications.detail.saas_actions.raised_request_preview') :this.intl.t('fs.applications.detail.saas_actions.select_action');
	}

	get subText() {
		return this.serviceRequestTriggered ? this.intl.t('fs.applications.detail.saas_actions.action_preview_msg') : this.intl.t('fs.applications.detail.saas_actions.take_action_msg');
	}

	prepareFormFieldsAndValidations() {
		this.srFields = this.store.peekAll('saas-action-field');
		this.formSchema = this.populateFormSchema();
		this.setValidations();
	}

	populateFormSchema() {
		let fields = this.srFields.toArray();
		let additionalFieldOptions = null;
		fields.forEach((item) => {
			item.hint = null;
				//Added temprorily to change DOM type, will remove once backend change it
				if(item.domType == "dropdown"){
					item.domType = "dropdown_blank";
				}
				if (item.custom ) {
					additionalFieldOptions = NEW_SOFTWARE_FORM_FIELDS[item.domType];
					this.customFieldOptions(item, additionalFieldOptions);
				}

				if (additionalFieldOptions) {
					Object.assign(item, additionalFieldOptions);
				}
		});
		return {
			name: 'new-service-request',
			formOptions: { class: 'ember-form' },
			fields: fields,
		}
	}

	setValidations() {
		let validationsJson = this.populateValidations(this.formSchema.fields);
		let Validations = buildValidations(validationsJson);
		this.modelSR.reopen(Validations);
	}

	populateValidations(fields) {
		let validationsJson = {};
		if (fields && fields.length > 0) {
			fields.forEach((field) => {
				let key = '';
				key = field.name;
				key = field.custom ? `customField.${key}` : camelize(key);

				// validations for mandatory fields
				let isRequiredField = field.required;
				if (isRequiredField) {
					let validationType = field.inputType === 'checkbox-field' ? 'checkbox-field' : 'default';
					validationsJson[key] = APPLICATION_SR_VALIDATORS[validationType];
				}

					// Additional field validations for url and number fields
					this.addFieldValidations(field, key, validationsJson);
			})
		}
		return validationsJson;
	}

	addFieldValidations(field, key, validationsJson) {
		let fieldType = field.inputType;
		if (FIELD_TYPES_TO_VALIDATE.includes(fieldType)) {
			let fieldValidation = APPLICATION_SR_VALIDATORS[fieldType];
			if (validationsJson[key]) {
				let validationArray = [validationsJson[key]];
				validationArray.push(fieldValidation)
				validationsJson[key] = validationArray;
			}
			else {
				validationsJson[key] = fieldValidation;
			}
		}
	}

	customFieldOptions(field, additionalFieldOptions) {
		if(field.domType === 'date') {
			additionalFieldOptions.fieldOptions = {
				allowClear: true,
				dateFormat: this.currentAccount.accountDateFormat
			}
		}
		else if(field.domType === "dropdown_blank") {
			additionalFieldOptions['placeholder'] = `${this.intl.t('fs.form.dropdown.select')}  ${field.label}`;
		}
	}

	@(task(function* () {
		yield this.store.query('saas-action-field', {}).then(() => {
			this.prepareFormFieldsAndValidations();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

	})) fetchSaasActionFields;

	@(task(function* () {
		if(this.serviceRequestTriggered){
			this.addCloseCallBack();
		}else if(this.srFields.length == 0){
			//Saas Item is not created flow
				let url = `saas_actions/create_service_item`;
				let options = {
					method: 'POST'
				};
				this.fetch.request(url, options)
					.then(() => {
					this.flashMessages.success(this.intl.t('fs.applications.detail.saas_actions.service_item_success'));
					this.fetchSaasActionFields.perform();
				}).catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		}else{
			let { validations } = yield this.modelSR.validate();
			if (validations.isValid ) {
				//Service Request creation
				this.triggerAction();
			}
		}
	})) dispatchAction;


	triggerAction(isReSend){
		let url = `saas_actions/trigger_action`;
		let selectedUsers = isReSend ? this.saasSrResponse.failure.join(',') : this.selectedUsers.join(',');
		let options = {
			method: 'POST',
			body: {
				user_ids : selectedUsers,
				requested_item_value_attributes : this.modelSR.serialize(),
				application_id: this.sam.id,
				aktion: this.modelSR.customField[`cf_app_actions_${this.currentAccount.id}`]
			}
		};
		this.serviceRequestTriggered = true;
		this.fetch.request(url, options)
		.then(() => {
			this.openSRStatus.perform();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.applications.detail.saas_actions.service_item_deleted'));
		});
	}

	checkSRStatus () {
		if(this.serviceRequestTriggered){
			let userIds = this.selectedUsers.join(',');
			let aktion = this.modelSR.customField[`cf_app_actions_${this.currentAccount.id}`];
			let url = `saas_actions/status?user_ids=${userIds}&application_id=${this.sam.id}&aktion=${aktion}`;
			let options = {
				method: 'GET',
			};

			return this.fetch.request(url, options)
				.then((data) => {
					if(this.serviceRequestTriggered){
						this.saasSrResponse = data;
						return data;
					}
			});
		}

	}

	@(task(function* () {
		let res = yield this.checkSRStatus();
		while(this.serviceRequestTriggered && res.status === 'in_progress') {
			yield timeout(this.statusPollingInterval);
			res = yield this.checkSRStatus();
		}
	})) openSRStatus;


	@action
	reSendSR(){
			//Service Request creation
			this.triggerAction(true)
	}

	@action
	takeAction(){
			this.setValidations();
			this.selectedUsers = this.args.selectedUsers;
			this.toggleModal = true;
			this.saasSrResponse = null;
	}

	@action
	addCloseCallBack(){
		this.serviceRequestTriggered = false;
		this.modelSR = this.store.createRecord('applicationSr', {customField: {[this.applicationNameFieldKey]: this.sam.name}});
		this.toggleModal = false;
	}
}
