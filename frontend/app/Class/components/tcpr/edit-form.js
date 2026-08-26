import Component from '@glimmer/component';
import { set, action, setProperties } from '@ember/object';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

// Ember Utils
import { isPresent } from '@ember/utils';
import { validator } from 'ember-cp-validations';
import { run } from '@ember/runloop';

// FS Utils
import translatePaths from 'freshservice/utils/translate-path-value';
import { rollbackCustomFields } from 'freshservice/utils/rollback-custom-fields-util';
import { openLinksInNewTab, removeInlineStyle } from 'freshservice/utils/common';
import { handleRequesterField } from 'freshservice/utils/modules/ticket/common';

// Constants
import {
	USER_DEPARTMENT_URL, BLOCK_CREATING_REQ_FLAG,
	DEPARTMENT, DEPARTMENT_ID, REQUESTER_ID, DESCRIPTION
 } from 'freshservice/constants/common/edit-form';
import { DESC_CONTAINER_CLASS } from 'freshservice/constants/tickets/details';


const EDIT_FORM_FIELD_VALIDATORS = {
	'requesterId': [
		validator('custom-email', {
			multiple: false,
			type: 'email',
			allowNonTld: true,
			extractFrom: 'details'
		}),
		validator('presence', true)
	]
};

export default class TCPREditFormComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service entityAssociations;
	@service currentAccount;
	@service propertyForm;

	// Constants that should be overridden by the child classes
	moduleBased = {
		addCommonFieldOpts : false,
		validationFields : [],
		schemaFields     : []
	};
	formFieldsSchema = [];

	hintConfig = {};

	@tracked showEditModal = false;
	@tracked editFormFields = null;
	@tracked formFields = [];
	@tracked validationsJson = {};
	@tracked fieldUpdated = false;

	descContainerClass = DESC_CONTAINER_CLASS;

	get modelType() {
		return this.moduleConfig?.modulePlural;
	}

	get model() {
		return this.args.model;
	}

	get requesterCreateable() {
		return !(this.currentAccount.hasTempFeature(BLOCK_CREATING_REQ_FLAG));
	}

	get deptSearchEnabled() {
		return this.currentAccount.hasFeature('department_search');
	}

	get disableEditBtn() {
		return this.args.isFormFieldsLoading || this.loadFormDependencies?.isRunning;
	}

	get initRequester() {
		return true;
	}

	_populateCommonEditFields(item, editItem) {
		// Requester Creatable feature check
		if(item.name === REQUESTER_ID){
			setProperties(editItem.fieldOptions, {
				'creatable': this.requesterCreateable,
				'allowCreateOnBlur': this.requesterCreateable,
				'allowClear': this.requesterCreateable
			});

		}

		// Populate choices for department field
		if(item.name === DEPARTMENT_ID && !this.deptSearchEnabled) {
			set(editItem, 'getChoices', this.formFields.findBy('name', DEPARTMENT).choices);
		}

		if(item.name === DESCRIPTION) {
			set(editItem, 'fieldOptions', {
				...editItem.fieldOptions
			});
		}

		return editItem;
	}

	@(task(function* () {
		// Fetch ticket form fields
		this.formFields = yield this.store.peekAll(`${this.moduleConfig.module}-form-field`);

		// Rollback all changed attributes in the model before opening edit-modal.
		rollbackCustomFields(this.model);
		this.entityAssociations.reset(this.moduleConfig.module);
		// TODO: Reset Property Form too
		this.model.rollbackAttributes();

		// Populate edit form Schema
		this.populateEditFields();
		this.populateValidationSchema();

		// For first time render of dept field
		if(this.deptSearchEnabled && this.args.model.departmentId) {
			this.args.model.departmentId = {
				id: parseInt(this.args.model.department.id),
				value: this.args.model.department.name
			};
		}

		if(this.initRequester) {
			const reqObj = this.createRequestObj(this.model.requester);
			this.model.requesterId = reqObj;
		}

		if(this.model.isServiceRequest && this.model.requestedFor) {
			const reqForObj = this.createRequestObj(this.model.requestedFor);
			this.model.requestedForId = reqForObj;
		}

		this.fieldUpdated = true;
	}).drop()) loadFormDependencies;

	populateEditFields() {
		let editFormFields = A([]);
		let editItem = null;

		this.formFieldsSchema.forEach((item) => {
			if(this.moduleBased.addCommonFieldOpts) {
				this.populateCommonFieldOptsForFields(item, this.formFields)
			}

			// requestedFor field is applicable only for SR.
			if((item.name === DEPARTMENT_ID && item.inputType === 'auto-complete' && !this.deptSearchEnabled) ||
				(item.name === DEPARTMENT_ID && item.inputType === 'power-select-field' && this.deptSearchEnabled)) {
				return;
			}

			// Deep copy item to avoid constant being manipulated
			editItem = Object.assign({}, item);

			if(this.moduleBased.schemaFields.includes(item.name)) {
				editItem = this.populateEditFieldsForModule(item, editItem)
			}
			else {
				editItem = this._populateCommonEditFields(item, editItem)
			}

			editItem && editFormFields.push(editItem);

		});
		translatePaths(editFormFields, this.intl);
		this.editFormFields = editFormFields;
	}

	populateValidationSchema() {
		let validationsJson = {};

		if(this.formFields.length > 0) {
			this.editFormFields.forEach((item) => {
				// Updating required of a field dynamically based on form fields configuration.
				if(item.name !== REQUESTER_ID) {
					let fieldName = (item.name === DEPARTMENT_ID) ? DEPARTMENT : item.name;
					let moduleField = this.formFields.filter((field) => field.name === fieldName);
					if(moduleField?.length === 1) {
						set(item, 'required',
							(moduleField[0].requiredForAgents !== undefined) ? moduleField[0].requiredForAgents : moduleField[0].required);
					}
				}

				/* added validations for requester field*/
				if(item.name === REQUESTER_ID) {
					validationsJson[REQUESTER_ID] = EDIT_FORM_FIELD_VALIDATORS[REQUESTER_ID];
				}

				if(this.moduleBased.validationFields.includes(item.name)) {
					validationsJson = this.populateValidationForModule(validationsJson, item)
				}

			});

		}
		this.validationsJson = validationsJson;
	}

	@action
	populateEditFormFields() {
		this.args.beforeEditFormOpen?.(this.model);
		this.updateFormFieldChange();
		this.loadFormDependencies.perform();
		this.toggleEditModal();
	}

	@action
	updateFormFieldChange() {
		this.fieldUpdated = false;
	}

	@action
	toggleEditModal() {
		this.showEditModal = !(this.showEditModal);
		if(!this.showEditModal) {
			run.next(() => {
				openLinksInNewTab(this.descContainerClass);
				removeInlineStyle(this.descContainerClass);
			}) //updating links & styles after edit save model
		}
	}

	@action
	modelFieldChange(object, propertyName, value) {
		if (propertyName === REQUESTER_ID && isPresent(value)) {
			value = handleRequesterField(value);
		}

		if(propertyName === REQUESTER_ID) {
			// user_id is added for a usecase where email should be always sent to handle secondary email not honored for ticket creation
			let deptId = propertyName === REQUESTER_ID ? (value?.id || value?.user_id) : value;
			if(value) {
				this.updateDepartment.perform(object, deptId);
			} else {
				set(object, DEPARTMENT_ID, null);
			}
			set(object, propertyName, value);
		} else {
			this.entityAssociations.reset(this.moduleConfig.module);
			set(object, propertyName, value);
		}
	}

	@task(function* (object, requesterId) {
		yield this.fetch
			.request(`${USER_DEPARTMENT_URL}?id=${requesterId}`, {}, true)
			.then((res) => res.json())
			.then(([department]) => {
				if(isPresent(department) && isPresent(department.id)) {
					if(this.deptSearchEnabled) {
						set(object, DEPARTMENT_ID, { id: parseInt(department.id), value: department.name });
					} else {
						set(object, DEPARTMENT_ID, parseInt(department.id));
					}
				} else {
					set(object, DEPARTMENT_ID, null);
				}
			});
	}) updateDepartment;

	@action
	handleSearchRequest(requestObj) {
		const newRequester = this.createRequestObj(requestObj);
		set(this.model, REQUESTER_ID, newRequester);
		this.updateDepartment.perform(this.model, newRequester.id);
	}

	@action
	createRequestObj(requestObj) {
		let { id, firstName, lastName, primaryEmail, email, phone, mobile } = requestObj;

		lastName = lastName || '';
		primaryEmail = primaryEmail ? `<${primaryEmail}>` : (email ? `<${email}>` : '');
		phone = (phone || mobile) ? `(${(phone || mobile)})` : '';

		let reqObj = {
			details: `${firstName} ${lastName} ${primaryEmail || phone}`,
			email: primaryEmail,
			id: parseInt(id),
			value: `${firstName} ${lastName}`
		};

		return reqObj;
	}

	// Methods that are used in child classes for overriding
	populateValidationForModule() {}
	populateEditFieldsForModule() {}
	populateCommonFieldOptsForFields() {}
}
