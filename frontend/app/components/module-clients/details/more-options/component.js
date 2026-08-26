import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { capitalize } from '@ember/string';
import {
	LOCATION_FORM,
	LOCATION_FORM_VALIDATION,
} from 'freshservice/constants/clients/forms';
import translatePaths from 'freshservice/utils/translate-path-value';
import { task } from 'ember-concurrency';
import { CLIENT_RELATED_MODULES } from 'freshservice/constants/clients/details';
import { handleFormFailure } from 'freshservice/utils/clients/common';

export default class MoreOptionsComponent extends Component {
	@service intl;
	@service router;
	@service flashMessages;
	@service store;
	@service currentUser;
	@service('clients') clientsService;
	@service formservFormSchema;
	@service('msp.department-form') departmentFormService;
	@tracked showEditModal = false;
	@tracked showDeleteModal = false;
	@tracked showErrors = false;
	@tracked disableSubmit = true;
	@tracked formSchema;
	formValidations;

	@reads('config.clientModel') clientModel;
	@reads('router.currentRoute.params.client_id') clientId;


	get module() {
		return this.args.module || this.args.options?.module;
	}

	get model() {
		return this.args.model || this.args.row;
	}

	get config() {
		return this.args.config || this.args.options?.config;
	}

	get isPrimary() {
		if (this.module === CLIENT_RELATED_MODULES.location) {
			return this.config.clientModel?.primaryLocationId == this.model.id;
		}
		return false;
	}

	get canShowLocations() {
		return (this.module === CLIENT_RELATED_MODULES.location) && (!this.config.hideEdit || this.config.canDelete || (this.clientsService.canManageClients && !this.isPrimary));
	}

	constructor() {
		super(...arguments);
		this.buildFormData();
	}

	@(task(function* () {
		try {
			yield this.clientModel.save({
				adapterOptions: {
					markAsPrimaryId: this.model.id,
				},
			});
			this.flashMessages.success(
				this.intl.t('fs.clients.flash_message.updation_success', {
					module: this.module,
				})
			);
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		}
	}).drop())
	markItemAsPrimary;

	@task(function* () {
		this.formSchema = yield this.departmentFormService.fetchFormFields({
			onBeforeFieldMap: this.onBeforeFieldMap.bind(this),
		});

		// for msp we dont need to show head name and prime user name fields
		if (this.formSchema.fields?.length) {
			const nonMspFields = ['head_name', 'prime_user_name', 'domain_names'];
			this.formSchema.fields = this.formSchema.fields.filter((item) => !nonMspFields.includes(item.name));
		}
	})
	generateFormSchema;

	@action
	buildFormData() {
		if (this.module === CLIENT_RELATED_MODULES.location) {
			this.formSchema = translatePaths(LOCATION_FORM, this.intl);
			this.formValidations = LOCATION_FORM_VALIDATION;
		}
		if (this.module === 'department') {
			this.generateFormSchema.perform();
		}
	}

	onBeforeFieldMap(field, processArgs) {
		// In case of department head and prime user, set fieldType to default_requester, such that the field is rendered as a searchable dropdown
		if (field.name === 'head_name' || field.name === 'prime_user_name') {
			field.fieldType = 'default_requester';
			processArgs.fieldType = 'auto-complete';
			processArgs._options.fieldOptions = {
				multiple: false,
				creatable: false,
			};
		}
		// For department - dropdown custom fields, BE expects the `value` to be sent in the payload
		if (field.type === 'custom_dropdown' && (field.dom_type === 'dropdown_blank' || field.dom_type === 'dropdown') && field.choices.length) {
			processArgs._options.optionValuePath = 'value';
			processArgs._options.allowNull = false;
			processArgs._options.fieldOptions = {
				allowClear: true
			}
		}
	}

	@action
	showEditModalSlider() {
		this.disableSubmit = true;
		if(this.module === 'department') {
			const { headName, headUserId, primeUserId, primeUserName } = this.model.getProperties('headName', 'headUserId', 'primeUserId', 'primeUserName');
			this.model.setProperties({
				headName: { id: headUserId, value: headName },
				primeUserName: { id: primeUserId, value: primeUserName }
			});
		}
		this.showEditModal = true;
	}

	@action
	markAsPrimary() {
		this.markItemAsPrimary.perform();
	}

	@action
	async deleteModel() {
		try {
			this.model.deleteRecord();
			await this.model.save();
			this.showDeleteModal = false;
			this.flashMessages.success(
				this.intl.t('fs.clients.flash_message.deletion_success', {
					module: this.intl.t(`fs.modules.${this.module}`),
				})
			);
			this.config?.deleteCallback(this.model);
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		}
	}

	@action
	onModelClose() {
		this.model?.rollbackAttributes?.();
		this.showEditModal = false;
		this.showErrors = false;
	}

	@action
	toggleDeleteModal(state) {
		this.showDeleteModal = state;
	}

	@action
	update(modelData, fieldName, value) {
		this.disableSubmit = false;
		// set on the model first
		modelData.set(fieldName, value);
	}

	@action
	async saveModel() {
		try {
			// Adding dynamic form validation for model
			this.showErrors = true;
			if(this.model) {
				this.module === 'department' ?
					this.departmentFormService.buildValidationSchema(this.model, this.formSchema.fields):
					this.model.reopen(this.formValidations);
			}
			let { validations } = await this.model.validate();
			if (!validations.isValid) {
				return;
			}
			await this.model.save({
				adapterOptions: {
					clientId: this.clientId,
				},
			});
			// If the module is location and the location is primary, update the clientModel's primary location
			if (this.isPrimary && this.module === CLIENT_RELATED_MODULES.location && +this.config.clientModel.metadata.location.id === +this.model.id) {
				this.config.clientModel.metadata.location = this.model;
			}
			this.showEditModal = false;
			this.flashMessages.success(
				this.intl.t('fs.clients.flash_message.updation_success', {
					module: this.intl.t(`fs.modules.${this.module}`)
				})
			);
			this.onModelClose();
		} catch (err) {
			handleFormFailure(this.flashMessages, this.intl, err);
		}
	}
}
