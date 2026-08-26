import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { camelize, decamelize, dasherize } from '@ember/string';
import { A } from '@ember/array';
import { pluralize } from 'ember-inflector';
import { set } from '@ember/object';

// Constants
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';
import { helpdeskDateFormats, helpdeskTimeFormats } from 'freshservice/constants/date-time';
import { LOCATION_LOOKUP_API, setLocationConfigForAutoComplete } from 'freshservice/constants/common/form-field-configs/default';
import { FILE_SIZE_40_MB_LIMIT } from 'freshservice/constants/attachments';

// For dynamic creation of model
import customFieldBase from 'freshservice/models/fragments/custom-field-base';
import { getOwner } from '@ember/application';
import { buildValidations } from 'ember-cp-validations';
import CustomFieldSerializer from 'freshservice/serializers/fragments/custom-field-base';

// Utils
import { unescapeHtml } from 'freshservice/utils/common';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import populateCustomFieldValidations from 'freshservice/utils/form-field-utils/custom-field-validation';
import { getAttrObj, getSupportedFileTypes } from 'freshservice/utils/form-field-utils/common';
import svgJar from 'freshservice/helpers/svg-jar';
import { getFileExtension } from 'freshservice/utils/common';

const FIELDS_MODEL_NAME = 'formserv-custom-field';

export default class DynamicFormService extends Service {

	@service store;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service flashMessages;
	@service intl;

	/* Custom object lookup fields can have conditions based on real time value of form fields, logged in user fields etc. 
	Except for form field values, all conditions are directly evaluated at backend but for form field conditions (including 'item_fields' as parent_value), we need to update the lookup url with real time field values.
	*/
	modifyCOLookupURL({ field, url, term, model, formKey, customFieldPrefix }) {
		const agentConditions = JSON.parse(field.fieldOptions.conditions)?.agent || [];
		const fieldConditions = agentConditions.filter(condition => condition.parent_value === "item_fields");
		const modelSerializedData = model.serialize();
		const customFieldsSerializedData = model.get(customFieldPrefix).serialize();

		let fieldsInQueryParams = [];

		if (fieldConditions.length) {
			fieldConditions.reduce((fieldsInQueryParams, condition) => {
				const fieldName = condition.value;
				if (customFieldsSerializedData[fieldName]) {
					fieldsInQueryParams.push(`field_hash[${fieldName}]=${customFieldsSerializedData[fieldName]}`); // for custom fields, need to check in customFields fragment
				} else if (modelSerializedData[decamelize(formKey)]?.[fieldName]) {
					fieldsInQueryParams.push(`field_hash[${fieldName}]=${modelSerializedData[decamelize(formKey)]?.[fieldName]}`);	// for default fields, need to check in model
				}
				return fieldsInQueryParams;
			}, fieldsInQueryParams);
		}
		if (fieldsInQueryParams.length){
			url += '&' + fieldsInQueryParams.join('&');
		}

		return {
			url, term
		}
	}

	setLookUpProperties({ field, module, formId, formKey, customFieldPrefix }) {

		const linkQuery = {
			field_name: field.name,
			module,
			form_id: formId,
		}

		const queryString = Object.entries(linkQuery)
			.map(([key, value]) => key + '=' + encodeURIComponent(value))
			.join('&')

		const link = `${field.fieldOptions.link}?${queryString}`;

		if (field.isLocationField) {
			field.locationLookupApiLink = `${this.fetch.host}${LOCATION_LOOKUP_API}`;
			setLocationConfigForAutoComplete(field, field, true);
		}
		else {
			field.set('link', link);
			field.set('optionTargetPath', 'results'); // results: the key used to extract the options from lookup_choices api response

			field.isAssetLookup && field.set('fieldOptions.optionsComponent', 'ui-components/dropdown/asset');
		}

		if (field.fieldOptions.data_source?.includes('bo_')) { // custom object lookup
			const fieldOptions = field.fieldOptions;
			fieldOptions.hasDefaultChoices = true;
			fieldOptions.sendFieldsDataAsQueryParams = true;
			fieldOptions.modifySearchQuery = (url, term, model) => this.modifyCOLookupURL({ field, url, term, model, formKey, customFieldPrefix });
			field.set('fieldOptions', fieldOptions);
			field.set('baseURL', link);

			// apply lazy loading for custom lookup fields
			if (this.currentAccount.hasTempFeature('ticket_custom_lookup')) {
				fieldOptions.optionsComponent = "ui-components/dropdown/options-component/lazy-load";
				fieldOptions.lazyLoadOptions = true;
			}
		}

		if (field.type === INPUT_TYPE_MAP.multi_lookup) {
			field.set('fieldOptions.multiple', true);
		}
	}

	setAttachmentFieldProperties(field, model, customFieldPrefix) {
		const supportedFileTypes = getSupportedFileTypes(field);
		const sizeLimitInMB = FILE_SIZE_40_MB_LIMIT / (1024 * 1024);
		field.setProperties({
			'label': `${field.label} ${this.intl.t('fs.form.attachfile.file_size_helptext', { size: sizeLimitInMB }) }`,
			'fieldOptions.svgImage': svgJar.compute(['attachment'], {
				width: 16,
				height: 16
			}).string,
			'fieldOptions.filePreviewComponentPath': 'ui-components/uploaded-file-preview',
			'fieldOptions.onFileUpload': (options) => this.onFileUpload(field, options, model, supportedFileTypes, customFieldPrefix),
			'accept': supportedFileTypes,
			'fieldOptions.onRemove': (options) => this.onFileRemove(field.name, options, model, customFieldPrefix),
			'fieldOptions.loaderComponentPath': 'app-components/loading-spinner',
			'fieldOptions.uploadButtonText': this.intl.t('fs.form.attachfile.title'),
			'fieldOptions.description': this.intl.t('fs.form.attachfile.description'),
			'fieldOptions.multiple': true,
			'fieldOptions.loadingPropertyName': 'isLoading',
			'fieldOptions.hintPosition': 'bottom',
			'fieldOptions.forceShowFieldError': false,	// forceShowFieldError: this key is added as for attachment field we need to show errors immediately instead of waiting for form submit event
			'fieldOptions.fieldSizeLimit': FILE_SIZE_40_MB_LIMIT,
			'fieldOptions.attachmentValidationMessageKeys': {
				fieldSizeLimitError: 'fs.validation.sr_attachment_validation.field_size_limit'
			}
		});
	}

	updateAttachmentCounter(model) {
		// In case the model is rolled back when file upload is in progress, the attachment count is reverted to 0. Hence, decrement operation is not required further when the file upload completes.
		model.inProgressAttachmentCount = Math.max(0, model.inProgressAttachmentCount - 1);
	}

	// onFileUpload is used as a callback on uploading the file for the first time as well as retrying the upload if it failed previously
	async onFileUpload(field, options, model, supportedFileTypes, customFieldPrefix) {
		const propName = field.name;
		const maxFilesAllowed = field?.fieldOptions?.formserv_maximum_number_of_files;
		const fieldName = `${customFieldPrefix}${propName}`;

		// To resolve the issue of not being able to upload same file again
		const fileInputSelector = document.querySelector(`[formserv-field-name="${fieldName}"] input[type="file"]`);
		fileInputSelector.value = null;

		const currentAttachments = model.get(fieldName) || A([]);
		let file;

		if (options.failed) {
			file = options;	// if the file is selected and its upload has failed, then we get the file record as options from retry function
		} else {
			// After upload, we get file metadata from upload api response. Hence, camelizing is required for keys to fit attachment ember model
			const camelizedOptions = Object.keys(options).reduce((acc, key) => {
				acc[camelize(key)] = options[key];
				return acc;
			}, {});
			file = this.store.createRecord('itil-attachment', camelizedOptions);

			currentAttachments.pushObject(file);
			model.set('isFormDataChanged', true);
		}

		const uploadedFilesSize = currentAttachments.reduce((combinedFileSize, file) => combinedFileSize + (file.contentFileSize || file.size), 0);

		const fileSize = file.contentFileSize || file.size;
		const fileName = file.contentFileName || file.name;

		const extension = getFileExtension(fileName);
		if (fileSize > FILE_SIZE_40_MB_LIMIT || !supportedFileTypes?.includes(extension)) {
			file.set('limitError', true);	// Retry option should not be given for files whose invalidity is independent of other files
		} else if(uploadedFilesSize > FILE_SIZE_40_MB_LIMIT || currentAttachments.length > maxFilesAllowed) {
			file.set('limitError', true);
			file.set('failed', true);	// Retry option should be given for files whose invalidity depends on other files
		} else {
			try {
				model.inProgressAttachmentCount += 1;	// incrementing the inProgressAttachmentCount to disable the update form button while attachments are being processed
				file.set('uploadOnProgress', true);
				file.set('failed', false);
				file.set('limitError', false);
				await file.save();
			} catch (err) {
				file.set('failed', true);
			} finally {
				file.set('uploadOnProgress', false);

				if(!file.deleted) {	// This check is added to handle scenario where the file is deleted while upload is in progress. In that case, counter for that file is already decremented by onFileRemove function.
					this.updateAttachmentCounter(model);
				}
			}
		}
		field.set('fieldOptions.forceShowFieldError', model.get(`validations.attrs.${customFieldPrefix}${propName}.isInvalid`));
	}

	async onFileRemove(propName, file, model, customFieldPrefix) {
		const currentAttachments = model.get(`${customFieldPrefix}${propName}`);
		currentAttachments.removeObject(file);	// need to first remove the association from parent model and then delete the record
		model.set('isFormDataChanged', true);
		file.set('deleted', true);

		if(file.uploadOnProgress) {
			this.updateAttachmentCounter(model);
		}
	}

	// adds classes to indentify parent and child fields in case of dependent and dynamic section fields for CSS application
	getFieldClasses(field) {
		const classNames = [];
		field.isNestedTopLevelParent && classNames.push('nested-parent-field') && field.set('isNested', true);
		field.isNestedChild && classNames.push('nested-child') && field.set('isNested', true);
		field.fieldOptions.isSection && classNames.push('section-parent-field');

		return classNames.length ? classNames.join(' ') : '';
	}

	setDateFieldProperties(field){
		field.set('fieldOptions.dateFormat', helpdeskDateFormats[this.currentAccount.dateFormat]);
		if (!field.fieldOptions.date_only) {
			field.set('fieldOptions.twentyFourHrFormat', helpdeskTimeFormats[this.currentUser.timeFormat]);
		}
	}

	setFieldTypeSpecificProperties({ field, model, customFieldPrefix, module, formId, formKey }) {
		switch (field.type) {
			case INPUT_TYPE_MAP.static_rich_text:
				field.set('label', unescapeAndSanitize([field.label, SANITIZE_OPTIONS]));
				break;
			case INPUT_TYPE_MAP.date:
				this.setDateFieldProperties(field);
				break;
			case INPUT_TYPE_MAP.file:
				this.setAttachmentFieldProperties(field, model, `${customFieldPrefix}.`);
				break;
			case INPUT_TYPE_MAP.lookup_bigint:
			case INPUT_TYPE_MAP.multi_lookup:
				this.setLookUpProperties({ field, module, formId, formKey, customFieldPrefix });
				break;
		}
	}

	setFieldsProperties({ form, model, formKey, module, customFieldPrefix, canEdit }) {
		const formId = form.form_id;

		// If the form specific custom field records are already present, don't push them in the ember store and just seek the records
		let fields = this.store.peekAll(FIELDS_MODEL_NAME)
			.filterBy('formId', formId);
		
		if (!fields.length) {
			this.store.pushPayload({ 'formserv-custom-fields': form.fields });
			fields = this.store.peekAll(FIELDS_MODEL_NAME).filterBy('formId', formId);
		}

		for (const field of fields) {
			field.setProperties({
				'fieldOptions.allowClear': true,
				'fieldOptions.escapeOptionText': true,
				label: (field.inputType !== "static-rich-text-field") ? unescapeHtml(field.label) : field.label,
				placeholder: unescapeAndSanitize([field.placeholder, SANITIZE_OPTIONS]),
				fieldClasses: this.getFieldClasses(field),
				disableCamelize: field.custom,
				customFieldPrefix: field.custom && `${customFieldPrefix}.`,
				fieldClass: !field.custom && formKey,
				editable: canEdit
			});

			this.setFieldTypeSpecificProperties({ field, model, customFieldPrefix, module, formId, formKey });

		}

		const customFields = fields.filter(field => field.parent === null);

		return [...customFields];
	}

	addValidations({ model, fields, formKey, customFieldPrefix }) {
		const validationsJson = populateCustomFieldValidations(fields, { shouldIncludeCustomFieldInName: true, customFieldPrefix, defaultFieldPrefix: formKey });

		const validations = buildValidations(validationsJson);
		model.reopen(validations);
	}

	/*
	 	Creates a dynamic model - which will be the extention of `models/fragments/custom-field-base` with form id as the name of fragment.
		CustomFieldSerializer is required to serialize the attachment field with hasMany relationships as we only need to send attachment ids in request DTO
	*/
	defineCustomFieldsModel({ module, formKey, form, forEdit, data = {} }) {
		const formId = form.form_id;
		const fields = this.store.peekAll(FIELDS_MODEL_NAME, {}).filterBy('formId', formId);
		const customFieldsFragmentName = `${module}-${dasherize(formKey)}-${formId}`;
		let fragmentModel;

		return new Promise((resolve) => {
			let modelStruct;
			if (!this.store._hasModelFor(`${customFieldsFragmentName}`)) {
				modelStruct = customFieldBase.extend(getAttrObj(fields, true));
				getOwner(this.store).register(`model:${customFieldsFragmentName}`, modelStruct);
				getOwner(this.store).register(`serializer:${customFieldsFragmentName}`, CustomFieldSerializer.extend());
			} else {
				modelStruct = this.store.modelFor(`${customFieldsFragmentName}`);
			}

			if (forEdit) {
				const dataAttributes = {...data};
				let normalized = {};
				// In response payload, we get embedded attachment file metadata for which we need to populate the attachment ember records
				modelStruct.relationshipsByName.forEach((relationship, key) => {
					if (relationship.kind === 'hasMany') {
						const modelType = pluralize(relationship.type);
						const values = data[key];
						delete dataAttributes[key];	// Delete has-many relationship data as it is not normalized properly while using this.store.normalize()
						if(values && values.length) {
							this.store.pushPayload({ [modelType]: values });
							const valueIds = values.map(value => value.id);
							const valueModels = this.store.peekAll(relationship.type).filter(({ id }) => valueIds.includes(parseInt(id)));
							normalized[key] = valueModels;
						}
					}
				});

				const normalizedAttrs = this.store.normalize(`${customFieldsFragmentName}`, dataAttributes).data.attributes;	// normalizing data attributes and relationship data separately
				normalized = {...normalized, ...normalizedAttrs};
				fragmentModel = this.store.createFragment(`${customFieldsFragmentName}`, normalized);
			}
			else {
				fragmentModel = this.store.createFragment(`${customFieldsFragmentName}`, data);
			}

			return resolve(fragmentModel);
		});
	}

	async getSchema({ form, model, forEdit = false, canEdit = true, data = {}, formKey, module }) {
		const customFieldPrefix = formKey ? `${formKey}.customFields` : 'customFields';
		const fieldsSchema = this.setFieldsProperties({ form, model, formKey, module, customFieldPrefix, canEdit });
		const customFieldModel = await this.defineCustomFieldsModel({ module, formKey, form, forEdit, data });
		model.set(customFieldPrefix, customFieldModel);

		this.addValidations({ model, fields: fieldsSchema, formKey, customFieldPrefix });

		return new Promise((resolve) => {
			return resolve({
				fieldsSchema: fieldsSchema,
				model: model
			});
		});
	}

	clearChildFieldValuesRecursively({ model, isEdit = false, sourceField, customFieldPrefix }) {
		sourceField?.fields.forEach(field => {
			const fieldPropertyName = customFieldPrefix + field.name;
			if (model.get(fieldPropertyName) != null) {
				try {
				model.set(fieldPropertyName, null);
				} catch (e) {
					// In case of a has Many relationship, there is no straight forward public API to understand that it is a hasMany and the public methods that currently exist requires developers to loop through all relationships to identify or use a private constructor based. Hence this simple but fail proof solution is adopted.
					model.set(fieldPropertyName, []);
				}
			}
			if(field.fields.length) {
				this.clearChildFieldValuesRecursively({ model, isEdit, sourceField: field, customFieldPrefix });
			}
		});
	}

	clearDynamicChildValues({ model, propertyName, formId, formKey, isEdit = false }) {
		const customFieldPrefix = formKey ? `${formKey}.customFields.` : 'customFields.';
		const fieldName = propertyName.replace(customFieldPrefix, '');
		const allFields = this.store.peekAll(FIELDS_MODEL_NAME);
		const sourceField = allFields.find(field => field.formId === formId && field.name === fieldName);

		this.clearChildFieldValuesRecursively({ model, isEdit, sourceField, customFieldPrefix });
	}

	updateFieldValue({ model, propertyName, value, formId, formKey, isEdit = false }) {
		const currValue = model.get(propertyName);

		// Check for preventing addon to reset the dynamic section or dependent child fields, since that is carried out by clearDynamicChildValues
		if (value === undefined && (currValue === null || currValue === undefined)) {
			return;
		}

		// Clear child field values and also use null value instead of undefined as only null is considered to be a changed attribute
		if (currValue !== value || value === undefined || value === null) {
			value = (value === "" || value === undefined) ? null : value;
			set(model, propertyName, value);

			this.clearDynamicChildValues({ model, propertyName, formId, formKey, isEdit });
		}
	}
}