import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { get, setProperties, set, computed } from '@ember/object';
import { task } from 'ember-concurrency';
import { NEW_SOFTWARE_FORM_FIELDS } from 'freshservice/constants/sam/application-fields';
import { URL_REGEX } from 'freshservice/constants/app-constants';
import { camelize } from '@ember/string';
import { validator, buildValidations } from 'ember-cp-validations';
import translatePaths from 'freshservice/utils/translate-path-value';
import { htmlSafe } from '@ember/template';

const DUPLICATE = 'duplicate_value';

const APPLICATION_FIELD_VALIDATORS = {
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

const FIELD_TYPES_TO_VALIDATE = ["number-field", "url-field"];

export default Component.extend({
	store: service(),
	intl: service(),
	fetch: service(),
	router: service(),
	isEdit: false,
	formSchema: null,
	model: null,

	init() {
		this._super(...arguments);

		if (!this.isEdit) {
			set(this, 'model', get(this, 'store').createRecord('sam', { status: 'managed' }));
		}

		translatePaths(NEW_SOFTWARE_FORM_FIELDS, this.intl);

		this.set('applicationFields', this.store.peekAll('application-field'));
		this.prepareFormFieldsAndValidations();
	},

	prepareFormFieldsAndValidations() {
		set(this, 'formSchema', this.populateFormSchema());
		this.setValidations();
	},

	navigateToOverview() {
		this.router.transitionTo('sam.show.overview', get(this, 'model.id'));
	},

	populateFormSchema() {
		let fields = get(this, 'applicationFields').toArray();
		let additionalFieldOptions = {};

		fields.forEach((item) => {
			if(!(item.name === "name" && !this.productDirectoryIntegration)) {
				if (item.custom) {
					additionalFieldOptions = NEW_SOFTWARE_FORM_FIELDS[item.domType];
					this.customFieldOptions(item, additionalFieldOptions);
				}
				else {
					additionalFieldOptions = NEW_SOFTWARE_FORM_FIELDS[item.name];
				}

				if (additionalFieldOptions) {
					Object.keys(additionalFieldOptions).forEach(key => {
						set(item, key, additionalFieldOptions[key]);
					});
				}

				if (item.name === "workspace_id") {
					const workspaces = this.currentUser.getPrivilegedWorkspaces('manage_ci');
					set(item, 'getChoices', workspaces);
					if (this.isEdit) {
						set(item, 'editable', false);
					} else {
						set(item, 'required', true);
						if (workspaces.length === 1) {
							set(this, 'model.workspaceId', workspaces[0].id);
							set(item, 'editable', false);
						} else {
							set(item, 'editable', true);
						}
					}
					set(item, 'hidden', this.currentAccount.isSingleWsMode);
				}
			}
		});
		return {
			name: 'new-software',
			formOptions: { class: 'ember-form' },
			fields: fields,
		}
	},

	customFieldOptions(field, additionalFieldOptions) {
		if(field.domType === 'date') {
			additionalFieldOptions.fieldOptions = {
				allowClear: true,
				dateFormat: this.currentAccount.accountDateFormat
			}
		}
		else if(field.domType === "dropdown_blank") {
			additionalFieldOptions['placeholder'] = `${get(this, "intl").t('fs.form.dropdown.select')}  ${get(field, 'label')}`;
		}
	},

	willDestroyElement() {
		this._super(...arguments);
		this.model && this.model.rollbackAttributes();
	},

	setValidations() {
		let validationsJson = this.populateValidations(get(this, 'formSchema.fields'));
		let Validations = buildValidations(validationsJson);

		if(this.model) {
			this.model.reopen(Validations);
		}
	},

	populateValidations(fields) {
		let validationsJson = {};
		if (fields && fields.length > 0) {
			fields.forEach((field) => {
				let key = '';
				key = get(field, 'name');
				key = get(field, 'custom') ? `customField.${key}` : camelize(key);

				// validations for mandatory fields
				let isRequiredField = get(field, 'required');
				if (isRequiredField) {
					let validationType = get(field, 'inputType') === 'checkbox-field' ? 'checkbox-field' : 'default';
					validationsJson[key] = APPLICATION_FIELD_VALIDATORS[validationType];
				}

				// Additional field validations for url and number fields
				this.addFieldValidations(field, key, validationsJson);

			})
		}
		return validationsJson;
	},

	addFieldValidations(field, key, validationsJson) {
		let fieldType = get(field, 'inputType');
		if (FIELD_TYPES_TO_VALIDATE.includes(fieldType)) {
			let fieldValidation = APPLICATION_FIELD_VALIDATORS[fieldType];
			if (validationsJson[key]) {
				let validationArray = [validationsJson[key]];
				validationArray.push(fieldValidation)
				validationsJson[key] = validationArray;
			}
			else {
				validationsJson[key] = fieldValidation;
			}
		}
	},

	resetCategoryFieldOptions(valuePath) {
		let categoryFieldOptions = get(this,'formSchema.fields').findBy('name', 'category');
		set(categoryFieldOptions, "optionValuePath", valuePath);
	},

	softwareOptionsDefault: computed('model.directoryRef', function() {
		return [{
			name: get(this,'model.name'),
			logo_url: get(this, 'model.directoryRef.logoUrl')
		}];
	}),

	softwareOptions: computed('model.directoryRef', function() {
		return this.isEdit ? this.softwareOptionsDefault : undefined
	}),

	buttonLabel: computed(function() {
		return this.isEdit
			? get(this, 'intl').t('fs.common.edit')
			: get(this, 'intl').t('fs.applications.add.new_software');
	}),

	productDirectoryIntegration:computed('currentAccount', function() {
		return this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial');
	}),

	// function to save or edit the application
	dispatchAction: task(function* (model) {
		let { validations } = yield model.validate();
		let errorMsg = '';
		let changedAttributes = Object.keys(model.changedAttributes());
		let refreshSummary = changedAttributes.includes('applicationType') || changedAttributes.includes('status');

		if(changedAttributes.includes('status') &&  model.changedAttributes()?.status[0] === 'ignored' && this.model.applicationType === 'saas' && this.model.allowStatusChange === false) {
			this.flashMessages.danger(htmlSafe(this.intl.t('fs.applications.detail.ignore_status_change_restricted', {count: 1})));
		} else {
			if (validations.isValid && model.get('hasDirtyAttributes')) {
				yield model.save().then((application) => {
					this.flashMessages.success(this.intl.t('fs.applications.add.messages.success', { 'name': application.name, 'isEdit': this.isEdit ? 'yes' : 'no' }));
					this.updateModal(false);
					if (this.isEdit) {
						// refreshing the route here to trigger the visibility check for the tabs
						this.loadModelData.perform(refreshSummary);
						this.navigateToOverview();
					} else {
						this.router.transitionTo('sam.show', application.id);
					}
					this.resetCategoryFieldOptions('name');
				})
				.catch((error) => {
					let intl =  this.intl;
					error.errors.forEach((error) => {
						if (error.code === DUPLICATE) {
							errorMsg = intl.t('fs.applications.errors.duplicate_field', { 'name': get(model, error.field).replace(/<[^>]+>/g, '').trim() })
						} else if (error.detail.code === "application_ignore_status_change_restricted") {
							errorMsg=htmlSafe(intl.t('fs.applications.detail.ignore_status_change_restricted', {count: 1}));
						}else{
							errorMsg = intl.t('fs.errors.something_went_wrong');
						}
						this.flashMessages.danger(errorMsg);
					});
				});
			}
		}

	}).drop(),

	actions: {
		softwareFieldChange(object, propertyName, value, optsObject) {

			if(this.productDirectoryIntegration && propertyName == 'name') {
				//Resetting default softwareOptions after the name is changed
				set(this,'softwareOptions', undefined);
				let directoryItem,
					manufacturer;
				directoryItem = optsObject.optionGroups.findBy('name', value);
				if (value && directoryItem.publisher_name) {
					let url = `vendors/search?q=${directoryItem.publisher_name}&qf=name`
					this.fetch.request(url)
					.then((res) => {
						let vendor = res.vendors.find(obj => {
							return obj.name === directoryItem.publisher_name;
						});
						if (vendor) {
							manufacturer = vendor;
						} else if (directoryItem.publisher_name) {
							//creating a publisher locally with id 0 as is is not available in vendor table
							manufacturer = { id: 0, name: directoryItem.publisher_name };
						}
						set(object, 'manufacturer', manufacturer);

						if (directoryItem.category && directoryItem.category[0]) {
							let categoryValue = {name: directoryItem.category[0]};
							this.resetCategoryFieldOptions('');
							set(object, 'category', categoryValue);
						}

						//In below set props, we are setting the directoryRefId and other properties to keep a relation with Software Directory Item
						setProperties(this, {
							'model.description': directoryItem.description,
							'model.directoryRefId': directoryItem.id,
							'model.applicationType': 'saas',
							'model.status': 'managed'
						});
						set(this,'directoryItem', directoryItem);
					})
				}
				else {
					set(this, 'model.directoryRefId', undefined);
				}
			}
			if(propertyName == 'category') {
				set(optsObject, "optionValuePath", "name");
			}
			set(object, propertyName, value);

		},
		addCloseCallBack() {
			get(this, 'model').deleteRecord();
			set(this, 'model', get(this, 'store').createRecord('sam', { status: 'managed' }));
			this.prepareFormFieldsAndValidations();
		},
		editCloseCallBack() {
			//Reseting softwareOptions with logoUrl
			set(this, 'softwareOptions', this.softwareOptionsDefault);
			this.resetCategoryFieldOptions('name');
			this.model.rollbackAttributes();
			this.navigateToOverview();
		}
	}
});
