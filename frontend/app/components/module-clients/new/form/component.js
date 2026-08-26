import { task } from 'ember-concurrency';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { buildValidations } from 'ember-cp-validations';
import { validator } from 'ember-cp-validations';
import populateValidations from 'freshservice/utils/populate-validations';
import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import { run } from '@ember/runloop';
import {
	CLIENT_ERROR_CODES,
	CLIENT_FORM_FIELD_SECTIONS,
	DEFAULT_VALUES_TO_SET,
	FORM_SCHEMA_SECTION_MAPPING,
} from 'freshservice/constants/clients/common';
import { getPortalFieldChecks } from 'freshservice/utils/clients/common';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';
import { NEW_CLIENT_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/client';
import translatePaths from 'freshservice/utils/translate-path-value';
import AllyUtils from 'freshservice/utils/ally-utils';
import { EMAIL_REGEX } from 'freshservice/constants/app-constants';
import { MSP_CLIENT_ID } from 'freshservice/constants/clients/common';
import { LOCATION_FORM_IN_CLIENT_FORM, SERVER_ERROR_FIELDS_MAP } from 'freshservice/constants/clients/forms';

export default class ModuleClientsNewFormComponent extends Component {
	@service formservFormSchema;
	@service store;
	@service flashMessages;
	@service intl;
	@service fetch;

	@tracked clientEntryModel = this.args.clientEntryModel;
	@tracked locationEntryModel = this.args.locationEntryModel;

	nullFormSchema = { fields: [] };
	@tracked clientFormSchema;
	@tracked emailDomainFormSchema;
	@tracked locationDomainFormSchema;
	@tracked contactDomainFormSchema;
	@tracked formScope = {
		showErrorMessage: false,
	};

	buttonsTargetId = this.args.buttonsTargetId || 'form-footer';
	submitBtnTxt = this.args.isEditMode
		? 'fs.form.button.update'
		: this.isModernUI ? 'fs.form.button.submit' : 'fs.form.button.create';

	moduleConfig = {
		fieldConfig: translatePaths(NEW_CLIENT_FIELD_CONFIG, this.intl),
	};

	constructor() {
		super(...arguments);
		this.loadFormDependencies.perform();
		AllyUtils.focusToElement('.form-title');
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get disableSubmit() {
		if (this.args.isEditMode) {
			return (
				this.saveClient.isRunning ||
				(!this.clientEntryModel?.hasDirtyAttributes &&
					!this.locationEntryModel?.hasDirtyAttributes)
			);
		}
		return this.loadFormDependencies.isRunning || this.saveClient.isRunning;
	}

	get showShimmer() {
		return this.loadFormDependencies.isRunning;
	}

	onAfterFieldMap(field, fieldConfig) {
		fieldConfig.parent_of = field.parent_of;
		if(field.name === 'portal') {
			fieldConfig.link = `${this.fetch.host}portals`;
		}
	}

	setDefaultValues(model, schema) {
		if (this.args.isEditMode) return;

		schema.fields.forEach((field) => {
			const hasDefault = DEFAULT_VALUES_TO_SET[field.name];
			const { defaultField, inputType, optionValuePath } = field;

			if (defaultField && hasDefault) {
				let isDropdown = inputType === 'power-select-field';
				if (isDropdown) {
					const hasPlaceholder = field.allowNull;
					if (field.getChoices.length && !hasPlaceholder) {
						const defaultValue = field.getChoices[0][optionValuePath];
						set(model, field.name, defaultValue);
					}
				}
			}
		});
	}

	@(task(function* () {
		window.RUMMetricsTimer && window.RUMMetricsTimer.start('client_create_form');
		if (!this.args.isEditMode) {
			this.clientEntryModel = this.store.createRecord('workspace', {
				templateType: 'it',
				primary: false
			});
			this.locationEntryModel = this.store.createRecord('location');
			this.clientEntryModel.set('locations', [this.locationEntryModel]);
		} else {
			if (!this.clientEntryModel.isFullyLoaded) {
				yield this.store.findRecord('workspace', this.clientEntryModel.id, {
					reload: true,
				});
			}
		}

		this.formSchema = yield this.formservFormSchema.generateFormSchema(
			'workspaceFormField',
			{
				onAfterFieldMap: this.onAfterFieldMap.bind(this)
			},
			this.moduleConfig.fieldConfig
		);

		const getSchemaForSection = (section) => {
			return {
				fields: this.formSchema.fields.filter(
					(field) => field.parent_of === section
				),
			};
		};

		FORM_SCHEMA_SECTION_MAPPING.forEach((schemaSection) => {
			// BE is not sending location fields in the response, so we need to use the LOCATION_FORM_IN_CLIENT_FORM
			if (schemaSection.schema === 'locationDomainFormSchema') {
				this[schemaSection.schema] =  translatePaths(LOCATION_FORM_IN_CLIENT_FORM, this.intl);
			} else {
				this[schemaSection.schema] = getSchemaForSection(schemaSection.section);
			}
		});

		if (this.args.isEditMode) {
			// remove field with name 'state' from clientFormSchema
			this.clientFormSchema.fields = this.clientFormSchema.fields.filter(
				(field) => field.name !== 'state'
			);
		}

		this.setDefaultValues(this.clientEntryModel, this.clientFormSchema);
		this.setValidations();
		window.RUMMetricsTimer && window.RUMMetricsTimer.stop('client_create_form');
	}).drop())
	loadFormDependencies;

	setValidations() {
		// client fields + email domain fields + primary contact fields
		const nonLocationFields = [
			...this.clientFormSchema.fields,
			...this.emailDomainFormSchema.fields,
			...this.contactDomainFormSchema.fields,
		];
		let validationsJSON = populateValidations(nonLocationFields, {
			camelize: true,
			disableCamelizeForCustomFields: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
		});

		// custom validations
		validationsJSON?.name.push(
			validator('length', {
				min: 2,
			})
		);
		validationsJSON?.pCEmail.push(
			validator('custom-email', {
				type: 'email',
				messageKey: 'fs.validation.invalid_email',
				multiple: false,
				regex: EMAIL_REGEX,
			})
		);
		validationsJSON.domain = [
			validator('custom-array-length-validator', {
				attributeName: 'domain',
				maxLength: 40,
			}),
			validator('msp-client-domains-validator', {
				allowBlank: true,
				attrKey: 'value',
				messageKey: 'fs.validation.invalid_msp_client_domain',
			}),
			validator('server-errors', {
				dependentKeys: ['model.serverErrors']
			})
		];

		const portalField = this.emailDomainFormSchema.fields.find((field) => field.name === 'portal');
		const isMSPClient = this.clientEntryModel.id == MSP_CLIENT_ID;
		if(portalField && (portalField.required || isMSPClient)) {
			validationsJSON.portal = [
				validator('presence', {
					presence: true,
					messageKey: 'fs.validation.select_atleast_1_portal',
				})
			];
		}

		const validations = buildValidations(validationsJSON);

		this.clientEntryModel.reopen(validations);

		// location fields
		let validationsJSONLocation = populateValidations(
			this.locationDomainFormSchema.fields,
			{
				camelize: true,
				disableCamelizeForCustomFields: true,
				customValidator: COMMON_FIELDS_VALIDATORS,
			}
		);
		const validationsLocation = buildValidations(validationsJSONLocation);
		this.locationEntryModel?.reopen(validationsLocation);
	}

	handleCustomUpdate(model, prop, value) {
		if(prop === 'portal') {
			let portal = null;
			let portalId = null;
			if(value !== null) {
				const { id } = value;
				const portalValue = this.store.peekRecord('portal', id) || this.store.push({ data: { 
					id: id,
					type: 'portal',
					attributes: {
						mainPortal: value.main_portal,
						name: value.name,
						portalUrl: value.portal_url,
						workspacesCount: value.workspaces_count,
					}
				}});
				portal = portalValue;
				portalId = +portalValue.id;
			}
			set(model, prop, portal);
			set(model, 'portalId', portalId);
			set(model, 'portal__warning', null);
			if(model.changedAttributes()?.portalId) {
				let [oldValue, newValue] = model.changedAttributes()?.portalId;
				if(oldValue) {
					oldValue = this.store.peekRecord('portal', oldValue);
				}
				if(newValue) {
					newValue = this.store.peekRecord('portal', newValue);
				}
				const { type, messages, iconClass } = getPortalFieldChecks(oldValue, newValue, this.clientEntryModel, this.intl);
				set(model, 'portal__warning', {
					type,
					messages,
					iconClass,
				});
			}
		}
	}

	@action
	formFieldUpdate(model, prop, value = null) {
		if(prop === 'portal') {
			this.handleCustomUpdate(model, prop, value);
		} else {
			set(model, prop, value);
		}
	}

	@action
	onFieldChange() {}

	@(task(function* () {
		this.clientEntryModel.serverErrors = {};
		set(this.formScope, 'showErrorMessage', true);
		let { validations: clientValidations } =
			yield this.clientEntryModel.validate();

		let locationValidations = null;
		if (!this.args.isEditMode) {
			({ validations: locationValidations } =
				yield this.locationEntryModel.validate());
		}

		let shouldProceedToSave = false;

		if (this.args.isEditMode) {
			shouldProceedToSave =
				this.clientEntryModel.hasDirtyAttributes && clientValidations.isValid;
		} else {
			shouldProceedToSave =
				(this.clientEntryModel.hasDirtyAttributes ||
					this.locationEntryModel.hasDirtyAttributes) &&
				clientValidations.isValid &&
				locationValidations.isValid;
		}

		if (shouldProceedToSave) {
			try {
				const result = yield this.clientEntryModel.save({
					adapterOptions: {
						shouldIncludeLocation: !this.args.isEditMode,
					},
				});
				this.closeAction({
					displayId: result.displayId ?? result.id,
				});
				const successKey = this.args.isEditMode
					? 'updation_success'
					: 'creation_success';
				this.flashMessages.success(
					this.intl.t(`fs.clients.flash_message.${successKey}`, {
						module: this.intl.t("fs.modules.client"),
						moduleName: 'client'
					})
				);
			} catch (errorResponse) {
				this.handleFormSubmitFailure(errorResponse);
			}
		} else {
			run.later(() => focusOnErrorField());
		}
	}).drop())
	saveClient;

	// used by standar handleFormSubmitFailure
	/* istanbul ignore next */
	get formFieldHash() {
		return {
			...this?.clientFormSchema?.fields,
			...this?.emailDomainFormSchema?.fields,
			...this?.contactDomainFormSchema?.fields,
			...this?.locationDomainFormSchema?.fields,
		};
	}

	get formSchemaSections() {
		return FORM_SCHEMA_SECTION_MAPPING.filter((sectionObj) => {
			return !this.args.isEditMode || sectionObj.section !== CLIENT_FORM_FIELD_SECTIONS.LOCATION;
		})
	}

	handleFormSubmitFailure(errorResponse) {
		const errors = errorResponse?.errors || [];
		const duplicateValueErrors = errors?.filter(
			(error) => error.code === CLIENT_ERROR_CODES.DUPLICATE_VALUE
		);
		if (duplicateValueErrors.length) {
			duplicateValueErrors.forEach((error) => {
				this.flashMessages.danger(error?.message, {
					htmlSafe: true
				});
			});
			return;
		}

		/** 
		 * Here we have to check for key detail inside each errors as it passes through 400 badrequest in application adapter
		 * As for now we have only one invalid field error for email domain and dont have any other.
		 **/
		const emailDomainError = errors?.find(
			(error) => error.detail?.code === 'invalid_value' && error.detail?.field === 'metadata.email_domains'
		)?.detail;
		if(emailDomainError?.field) {
			const fieldKey = SERVER_ERROR_FIELDS_MAP[emailDomainError.field] || emailDomainError.field;
			this.clientEntryModel.serverErrors[fieldKey] = emailDomainError.message;
			return;
		}

		// generic handling
		/* istanbul ignore next */
		handleFormSubmitFailure(
			this.flashMessages,
			this.intl,
			errorResponse,
			this.formFieldHash
		);
	}

	unloadRecords() {
		set(this?.clientEntryModel, 'portal__warning', null);
		if (this.clientEntryModel && this.clientEntryModel.isNew) {
			this?.clientEntryModel.unloadRecord();
		}
		if (this.locationEntryModel && this.locationEntryModel.isNew) {
			this?.locationEntryModel.unloadRecord();
		}
	}

	@action
	closeAction(...args) {
		this.args.closeAction(...args);
	}

	@action
	cancelForm() {
		this.args.cancelForm();
	}

	willDestroy() {
		this.unloadRecords();
		super.willDestroy(...arguments);
	}
}
