import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set, action, computed, setProperties } from '@ember/object';
import { capitalize } from '@ember/string';

import { validator, buildValidations } from 'ember-cp-validations';
import { task, timeout } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';

import ENV from 'freshservice/config/environment';

import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { getErrorToasterMessage } from 'freshservice/utils/form-field-utils/common';

import { BUILD_FORM_SCHEMA } from 'freshservice/constants/common/add-new-requester';
import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import { EMAIL_VALIDATION_REGEX } from 'freshservice/constants/app-constants';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class ModuleItilCommonAddNewRequesterComponent extends Component {
	formId = 'add-new-requester-form';
	module = this.args.module;
	userTitle = ENV.APP.mspEnabled ? this.intl.t('fs.common.contact_small_case') : this.intl.t('fs.common.requester_small_case');
	addNewRequesterLinkTranslationPath = ENV.APP.mspEnabled ? 'fs.common.add_new_user.add_new_contact' : 'fs.common.add_new_user.add_new_requester';

	@service intl;
	@service store;
	@service fetch;
	@service currentAccount;
	@service flashMessages;
	@service moduleFields;
	@service('freshid-user-info') freshidUserInfo;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;

	@tracked showErrorMessage;
	@tracked formSchema;
	@tracked userExistsInCurrentAccount;
	@tracked userExistsInOrg;
	@tracked userEmailExists;
	@tracked userExistAsAliasInOrg;
	@reads('currentAccount.isFreshidV2Account') isFreshidV2Account;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@computed('formSchema.fields.@each.editable')
	get updatedFormSchema() {
		return deepCloneNestedObject(this.formSchema);
		// dynamic-form-for updates its model only on deep coping,
		// need to revisit the logic to find better approach to handle the case when we have big fieldSchema
	}

	get disableSubmit() {
		return this.userExistsInCurrentAccount || this.createRequester.isRunning || this.getRequesterInfo.isRunning || this.userExistAsAliasInOrg;
	}

	get parentWorkspaceId() {
		return this.args?.parentModel?.workspaceId;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get shouldAppendWorkspaceField() {
		return false;
	}

	constructor() {
		super(...arguments);
		this.initializeData();
	}

	initializeData() {

		// Pre-requisites : Parent component takes care of the `this.moduleFields.fetchModuleFields.perform()`
		// invocation to fetch all module fields data.
		let departmentField = this.moduleFields.getFormField('department', this.module);

		this.modelSchema = this.store.createRecord('requester', {
			...(this.shouldAppendWorkspaceField
				? { workspaceId: this.parentWorkspaceId }
				: {}),
		});
		this.preSelectedWorkspace = (this.shouldAppendWorkspaceField && this.parentWorkspaceId) ? this.store.peekRecord('workspace', this.parentWorkspaceId).toJSON() : null;
		this.prepareFormSchema.perform(departmentField);
	}

	@(task(function* (departmentField) {
		try {
			yield this.fetch.request('requester-fields/meta').then((data) => {
				this.formSchema = BUILD_FORM_SCHEMA(data, this.isFreshidV2Account, departmentField, this.currentAccount.hasFeature('department_search'), this.shouldAppendWorkspaceField, this.preSelectedWorkspace);
				this.formSchema.formOptions = { formId: this.formId, allowRenderLikeSIC: this.args.allowRenderLikeSIC };

				translatePaths(this.formSchema, this.intl);
			});
		} catch(e) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	prepareFormSchema;

	setModelValidations() {
		let validationsJson = this.populateValidations(this.formSchema.fields);
		let validations = buildValidations(validationsJson);
		this.modelSchema.reopen(validations);
	}

	trim(value) {
		return value?.trim();
	}

	populateValidations(fields) {
		let validationsJson = {};

		if(fields && fields.length > 0) {
			let key;
			let isFreshidV2Account = this.isFreshidV2Account;
			let trim = this.trim;

			fields.forEach(field => {
				key = field.name;

				if(field.required) {
					validationsJson[key] = [validator('presence', { presence: true })];
				}

				if(key === 'firstName') {
					validationsJson[key].push(validator('length', { max: isFreshidV2Account ? 128 : 255 }));
				}

				key === 'lastName' && (validationsJson['lastName'] = validator('length', { max: isFreshidV2Account ? 128 : 255 }));

				// among the fields (email or work phone or mobile phone)
				// only one of the field is mandatory during requester creation.
				if(key === 'primaryEmail') {
					// if account is in v0 we won't show mobile phone field
					// so ignore mobile phone validation.
					let computeEmail = isFreshidV2Account ? 'model.{phone,mobile}' : 'model.phone';
					let computeEmailFormat = isFreshidV2Account ? 'model.{phone,mobile,primaryEmail}' : 'model.{phone,primaryEmail}';

					validationsJson['primaryEmail'] = [
						validator('presence', {
							presence: true,
							ignoreBlank: true,
							disabled: computed(computeEmail, function () {
								if(isFreshidV2Account) {
									return trim(this.model.phone) || trim(this.model.mobile);
								} else {
									return trim(this.model.phone);
								}
							}),
							message: this.intl.t('fs.validation.fill_atleast_one_field'),
						}),
						validator('length', { max: 255 }),
						validator('format', {
							type: 'email',
							disabled: computed(computeEmailFormat, function () {
								if(isFreshidV2Account) {
									return (!this.model.primaryEmail && (this.model.phone || this.model.mobile));
								} else {
									return this.model.phone && !this.model.primaryEmail;
								}
							}),
						}),
					];
				}

				if(key === 'phone') {
					// if account is in v0 we won't show mobile phone field
					// so, ignore mobile phone validation.
					let computeWorkPhone = isFreshidV2Account ? 'model.{primaryEmail,mobile}' : 'model.primaryEmail';

					validationsJson['phone'] = [
						validator('length', { max: isFreshidV2Account ? 50 : 255 }),
						validator('presence', {
							presence: true,
							ignoreBlank: true,
							disabled: computed(computeWorkPhone, function () {
								if(isFreshidV2Account) {
									return trim(this.model.primaryEmail) || trim(this.model.mobile);
								} else {
									return trim(this.model.primaryEmail);
								}
							}),
							message: this.intl.t('fs.validation.fill_atleast_one_field')
						})
					];
				}

				if(isFreshidV2Account && key === 'mobile') {
					// if account is in v2, only then we show mobile phone field
					// so validation added only on that case.
					validationsJson['mobile'] = [
						validator('length', { max: 50 }),
						validator('presence', {
							presence: true,
							ignoreBlank: true,
							disabled: computed('model.{primaryEmail,phone}', function () {
								return trim(this.model.primaryEmail) || trim(this.model.phone);
							}),
							message: this.intl.t('fs.validation.fill_atleast_one_field')
						})
					];
				}
			}, this);
		}

		return validationsJson;

		// FIXME: BUG: error border not occurring for (email, work phone, mobile phone)
		// when we fill and clear all there values. Need to check in form addon.
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: '.add-new-requester-modal',
			submitBtnSelector: '#add-new-requester-form-footer button[type="submit"]'
		});
	}

	@(task(function* (model) {
		this.userEmailExists = false;
		this.setModelValidations();
		let { validations } = yield model.validate();

		if(validations.isValid) {
			let adapterOptions = {
				isAddNewRequesterPopUpSave: true,
				skipMandatoryFieldValidations: this.args.skipMandatoryFieldValidations
			};
			return this.modelSchema
				.save({ adapterOptions: adapterOptions })
				.then((data) => {
					set(this, 'modelSchema', this.store.createRecord('requester', {}));

					this.setModelValidations();
					this.args.onNewRequesterSubmit(data);
					this.flashMessages.clearMessages();
					this.flashMessages.success(this.intl.t('fs.common.add_new_user.requester_created', { requester: this.userTitle }));
				})
				.catch(({ errors = [] }) => {
					// V0 Case
					this.flashMessages.clearMessages();
					let multipleFieldError = errors.length > 1? errors.filter(error => error.detail?.field) : [];
					const mappedEmailDomainError = errors?.find((error) => {
						return error.code === 'email_domain_mapped_to_another_client' || error.detail?.code === 'email_domain_mapped_to_another_client'
					});
					let errorMsg = null;
					let errorFieldsMap = {
						primary_email: 'fs.common.user_fields.email',
						first_name: 'fs.common.user_fields.first_name',
						last_name: 'fs.common.user_fields.last_name',
						work_phone_number: 'fs.common.user_fields.phone_number',
						mobile_phone: 'fs.common.user_fields.mobile_phone',
						phone_number: 'fs.common.user_fields.phone_number',
						department_ids: ENV.APP.mspEnabled ? 'fs.common.department_msp' : 'fs.common.department'
					};

					let getFieldName = (fieldName) => {
						if(fieldName in errorFieldsMap){
							return this.intl.t(errorFieldsMap[fieldName]);
						} else {
							return capitalize(fieldName.split('_').join(' '));
						}
					}

					if(errors.length && errors[0].field === 'primary_email') {
						this.userEmailExists = true;
					} else if(mappedEmailDomainError) {
						this.flashMessages.danger(mappedEmailDomainError.detail.message ?? mappedEmailDomainError.message, {
							destroyOnClick: false,
							sticky: true,
							htmlSafe: true
						});
					} else if(multipleFieldError.length) {
						errorMsg = getErrorToasterMessage(errors, getFieldName, this.intl);
						this.flashMessages.danger(errorMsg, {
							destroyOnClick: false,
							sticky: true,
							htmlSafe: true
						});
					} else {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					}
				});
		} else {
			run.later(() => {
				const formContainer = document.querySelector('#add-new-requester-form');
				formContainer && focusOnErrorField(formContainer, 'input, [tabindex="0"]');
			});
		}
	}).drop())
	createRequester;

	@(task(function* (newEmail) {
		yield timeout(300); // added debounce to make api call after user enters email address

		let data = yield this.freshidUserInfo.getUserInfo.perform(newEmail);

		this.userExistsInCurrentAccount = false;
		this.userExistsInOrg = false;
		this.userExistAsAliasInOrg = false;

		if(data.user_alias_taken) {
				this.userExistAsAliasInOrg = true;
				this.freshidUserInfo.changeFieldEditableValue(this.formSchema, true, false, false);
		} else if(data.user_info) {
			this.freshidUserInfo.setModelProperties(this.modelSchema, data.user_info);

			if(data.existing_user) {
				this.userExistsInCurrentAccount = true;
				this.freshidUserInfo.changeFieldEditableValue(this.formSchema, true, false, false);
			} else {
				this.userExistsInOrg = true;
				this.freshidUserInfo.changeFieldEditableValue(this.formSchema, false, true, false);
			}
		} else {
			this.freshidUserInfo.setModelProperties(this.modelSchema);
			this.freshidUserInfo.changeFieldEditableValue(this.formSchema, false, false, true);
		}
	}).restartable())
	getRequesterInfo;

	@action
	update(model, property, value) {
		// In case of workspace autocomplete field, we will receive the entire workspace object.
		// This field is applicable only for MSP accounts.
		if(value && property === 'workspaceId') {
			set(model, property, value.id || undefined);
			return;
		}

		set(model, property, value || undefined);

		if(value && property === 'primaryEmail') {
			const isEmailValid = EMAIL_VALIDATION_REGEX.test(value); 
			if(this.isFreshidV2Account && isEmailValid) {
				this.getRequesterInfo.perform(value);
			}
		}
	}

	@action
	onClose() {
		this.abortRequesterCreation();
		this.args.closeAction?.();
	}

	@action
	abortRequesterCreation() {
		this.freshidUserInfo.setModelProperties(this.modelSchema);
		setProperties(this.modelSchema, { primaryEmail: undefined, department: undefined });

		if(this.isFreshidV2Account) {
			this.freshidUserInfo.changeFieldEditableValue(this.formSchema, false, false, true);
			this.userExistsInCurrentAccount = false;
			this.userExistsInOrg = false;
		} else {
			this.userEmailExists = false;
		}
	}

	@action
	onFocusIn() {
		this.initCtrlEnterService();
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();
		this.modelSchema.rollbackAttributes();
	}
}
