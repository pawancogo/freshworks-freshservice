import Component from '@ember/component';
import {inject as service} from '@ember/service';
import {
	get,
	set,
	setProperties
} from '@ember/object';
import { task } from 'ember-concurrency';
import { FIELD_TYPES, CATALOG_ITEM_ID, LOOKUP_ID } from 'freshservice/constants/business-object-constants';
import { validator, buildValidations } from 'ember-cp-validations';


export default Component.extend({
	store: service(),
	intl:service(),
	currentAccount: service(),

	model: null,
	clonedModel: null,
	fieldTypes: FIELD_TYPES,
	disableBtn: false,
	errorMessage: '',
	markAsIdentity: false,
	hasTextFields: false,
	disableReqCheckbox: false,

	// Lifecycle methods
	init() {
		this._super(...arguments);
		this.model.copy().then((clone) => {
			set(this, 'clonedModel', clone)
		});

		// Set Identity checkbox state, based on field name
		if(this.model.type === "TEXT" && this.model.name === this.parentModel.formOptions.fs_identity_fields)
			set(this, 'markAsIdentity', true);
		else{
			set(this, 'markAsIdentity', false);
			let textFieldsCount = this.parentModel.fields.filter(field => (field.type === "TEXT")).length;
			set(this, 'hasTextFields', textFieldsCount);
		}
		set(this, 'disableReqCheckbox', this.disableField);
	},

	willDestroyElement() {
		this.clonedModel.deleteRecord();
	},

	populateValidations(model) {
		let validationsJson = {};
		if((model.fieldOptions.fieldType) && (model.fieldOptions.sourceId == null || model.fieldOptions.sourceId == undefined)) {
			validationsJson['sourceId'] = validator('presence', {
												presence: true,
												message: get(this, 'intl').t('fs.business_objects.select_any_options')
											});
			return validationsJson;
		} else {
			if(model.fieldOptions.fieldType != LOOKUP_ID && model.fieldOptions.sourceId == CATALOG_ITEM_ID && !model.fieldOptions.catalogItemId) {
				validationsJson['catalogItemId'] = validator('presence', {
													presence: true,
													message: get(this, 'intl').t('fs.business_objects.select_any_options')
												});
				return validationsJson;
			}
			if((model.fieldOptions.fieldType == 2 || model.fieldOptions.fieldType == 3) && (model.fieldOptions.fieldId == null || model.fieldOptions.fieldId == undefined)) {
				validationsJson['fieldId'] = validator('presence', {
												presence: true,
												message: get(this, 'intl').t('fs.business_objects.select_any_options')
											});
				return validationsJson;
			}
		}
		return validationsJson;
	},

	// Function to dynamically set validations to a model(Field Properties Model)
	setValidations(){
		let validationsJson = this.populateValidations(this.clonedModel);
		let Validations = buildValidations(validationsJson);
		get(this, 'clonedModel.fieldOptions').reopen(Validations);
	},

	// Check for duplicate field names before creating fields
	checkIfNoDuplicate: function(list, current) {
		const duplicate = list.filter(field => (field._id != current._id && field.label.trim().toLowerCase() === current.label.trim().toLowerCase())),
			isValid = duplicate < 1;
		if(!isValid)
			set(this, 'errorMessage', `${get(this, 'intl'). t(`fs.this`)} ${get(this, 'intl'). t(`fs.business_objects.form.label`)} ${get(this, 'intl'). t(`fs.validation.duplicate_value`)}`);
		return isValid;
	},

	// Check if the name contains dd1, dd2, like this in prefix, it's not allowed in Lego's API
	// to create a field with Label like 'Agent Details dd1'
	checkForDDSuffix: function(model) {
		const regex = /dd[0-9]/ig,
			splitReg = /[_\s]/g,
			isValid = !(regex.test(model.label.split(splitReg).pop()));
		if(!isValid)
			set(this, 'errorMessage', get(this, 'intl'). t(`fs.business_objects.errors.field_suffix`))
		return isValid;
	},

	// Create (or) Edit Field in a Business Object
	submitField: task(function* () {

		if (this.clonedModel.label) {
			set(this, 'clonedModel.label', this.clonedModel.label.trim());
		}

		set(this, 'disableBtn', true);
		let { validations } = yield this.clonedModel.validate();
		// Field level validations Check
		if(validations.isValid) {
			this.setValidations();
			let fieldValidations = yield this.clonedModel.fieldOptions.validate();
			// Field Properties Level Validations
			if(fieldValidations.validations.isValid) {

				this.clonedModel.set('hasErrors', false);
				this.clonedModel.fieldOptions.set('hasErrors', false);

				// Check for duplicate Field names
				if(this.checkIfNoDuplicate(this.parentModel.fields, this.clonedModel) && this.checkForDDSuffix(this.clonedModel)) {
					this.parentModel.rollbackAttributes();
					let currentIDField = get(this,'parentModel.formOptions.fs_identity_fields');
					if(this.markAsIdentity){
						// Show confirm before overwriting identity field
						if(currentIDField && currentIDField !== this.model.name && get(this, 'clonedModel.showConfirm') !== true){
							let currentIDFieldName = this.parentModel.fields.find(field => (field.name === currentIDField))?.label;
							this.clonedModel.set('currentIDFieldName', currentIDFieldName);
							this.clonedModel.set('showConfirm', true);
							return;
						}
						else{
							let id_field = this.model.name || this.clonedModel.label.split(' ').join('_').toLowerCase();
							set(this,'parentModel.formOptions', { ...this.parentModel.formOptions, fs_identity_fields: id_field });
						}
					}
					else{
						if(currentIDField && currentIDField === this.model.name){
							delete this.parentModel.formOptions.fs_identity_fields;
						}
						set(this,'parentModel.formOptions', { ...this.parentModel.formOptions });
					}

					// set searchable true for new non SECTION fields
					if(
						!this.clonedModel._id &&
						this.clonedModel.type !== 'SECTION' &&
						this.parentModel.formOptions.searchable_entity === 'true'
					){
						this.clonedModel.searchable = true;
					}

					this.model.setProperties(this.clonedModel.serialize());
					get(this,'parentModel.fields').addObject(this.model);
					this.parentModel.save()
						.then(() => {
							setProperties(this, {
								'disableBtn': false,
								'toggleCreateModal': false,
								'refreshObjectRecords': true
							})
						})
						.catch((errorResponse) => {
							let errMsg = errorResponse?.errors[0]?.detail?.message;
							setProperties(this, {
								'disableBtn': false,
								'refreshObjectRecords': true
							})
							this.flashMessages.danger(errMsg || this.intl.t('fs.errors.something_went_wrong'));
							this.parentModel.rollbackAttributes();
						})

				} else {
					set(this, 'disableBtn', false);
					get(this, 'flashMessages').danger(this.errorMessage);
				}
			} else {
				setProperties(this, {
					'disableBtn': false,
					'clonedModel.fieldOptions.hasErrors': true
				})
			}

		} else {
			setProperties(this, {
					'disableBtn': false,
					'clonedModel.hasErrors': true
				})
		}
	}).drop(),

	actions: {
		setDropdownFields() {
			get(this, 'setDropdownFields')();
		},
		saveField() {
			this.submitField.perform();
		},
		cancelConfirm(){
			setProperties(this, {
				'disableBtn': false,
				'clonedModel.showConfirm': false
			})
		},
		disableRequiredField(field) {
			set(this, 'model.required', field);
			set(this, 'disableReqCheckbox', field);
		}
	}
});
