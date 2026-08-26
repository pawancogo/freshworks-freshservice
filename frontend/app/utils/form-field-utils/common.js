import { isPresent } from '@ember/utils';
import { capitalize } from '@ember/string';
import { attr, hasMany } from '@ember-data/model';
import { set } from '@ember/object';

import { isObjectEmpty } from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { DEFAULT_PLANNING_FIELDS } from 'freshservice/constants/changes/common';
import { LIFECYCLE_ERROR_MESSAGE_NAV_KEYS } from 'freshservice/constants/lifecycle-handler';
import { INPUT_TYPE_MAP, ATTR_MAP } from 'freshservice/constants/common/custom-field-map';
import { FILE_SIZE_40_MB_LIMIT , DEFAULT_FILE_SIZE_LIMIT} from 'freshservice/constants/attachments';
import svgJar from 'freshservice/helpers/svg-jar';
import { camelize } from '@ember/string';
import { getFileExtension } from 'freshservice/utils/common';
import { A } from '@ember/array';

const JPG_FILE_EXTENSION = '.jpg';
const JPEG_FILE_EXTENSION = '.jpeg';

import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
/**
 * @name parseFieldsRecursive
 * @description
 * 	Invokes `fieldCallback` on each field, recursively at all levels,
 * 	allowing for any value set/reset operations on field level.
 * @param {[FormFieldModel]} formFields
 * @param {Function} fieldCallback
 */
const parseFieldsRecursive = (formFields, fieldCallback) => {

	const run = (_field) => {
		fieldCallback?.(_field);

		if (_field.fields && _field.fields.length > 0) {
			iterate(_field.fields);
		}
	};

	const iterate = (_fields) => _fields.forEach(run);

	iterate(formFields);
};

/**
 * Builds a map of field names to field schemas for formula field dependency lookup.
 *
 * @param {Array} fields - Array of field schema objects
 * @returns {Object} Map of field name -> field schema
 */
const setupFieldSchemaMap = (fields) => {
	const fieldIdSchemaMap = {};

	const processFields = (fieldList) => {
		fieldList && fieldList.forEach((field) => {
			if (field.name) {
				set(fieldIdSchemaMap, field.name, field);
			}
			// Recursively process nested fields (including section fields)
			if (field.fields && field.fields.length > 0) {
				processFields(field.fields);
			}
		});
	};

	processFields(fields);

	return fieldIdSchemaMap;
};

/**
 * @name focusOnErrorField
 * @description
 * 	Move the focus to the first field with error
 *  to help user to understand the error and for better user experience.
 * @param {DOMObject} parentSelector
 * @param {String} formElementInputSelector - Selector used for focusing the input element inside the parent selector
 * @param {Number} verticalOffset
 */
const focusOnErrorField = (parentSelector = document, formElementInputSelector = 'input, button, [tabindex="0"]', verticalOffset = 70) => {
	let firstErrorField = parentSelector.querySelector('.form-field--has-errors');
	firstErrorField?.scrollIntoView();
	firstErrorField?.querySelector(formElementInputSelector)?.focus();
	window.scrollTo(0, window.scrollY - verticalOffset);
};

const getErrorToasterMessage = (errors, getFieldName, intl) => {
	let multipleFieldErrors = errors.filter(error => error.detail.field);
	let multiFieldDisplayValues = [];
	let errorMsg = '';

	let fieldDisplayValue;
	if(multipleFieldErrors.length > 1) {
		multipleFieldErrors.forEach((element) => {
			multiFieldDisplayValues.push(getFieldName(element.detail.field));
		});

		errorMsg += `${intl.t('fs.validation.invalid_value', { property: '' })}<ul>`;
		multiFieldDisplayValues.forEach(errorKey => {
			errorMsg += `<li>${errorKey}</li>`;
		});

		errorMsg += `</ul>`;
	} else if(multipleFieldErrors.length) {
		let errorDetail = multipleFieldErrors[0].detail;
		if(errorDetail.field === 'status') {
			if(errorDetail.code === 'task_sequencing_status_failure'){
				errorMsg = intl.t('fs.errors.task_sequencing_status_failure');
			} else if(errorDetail.code === 'task_sequencing_blocked_status'){
				errorMsg = intl.t('fs.errors.task_sequencing_blocked_status');
			} else {
				errorMsg = intl.t('fs.errors.deleted_status');
			}
		} else if(errorDetail.field === 'status_stateflow') {
			fieldDisplayValue = getFieldName('status')?.toLowerCase();
			errorMsg = intl.t('fs.changes.errors.invalid_status_for_stateflow', { status_label: fieldDisplayValue });
		} else if(errorDetail.field === 'max_limit_reached'){
			errorMsg = intl.t('fs.errors.max_limit_reached');
		} else if (errorDetail.field === 'agent_group_id') {
			errorMsg = intl.t('fs.tickets.errors.invalid_agent_group');
		} else if (errorDetail.field === 'already_associated') {
			errorMsg = intl.t('fs.tickets.errors.already_associated');
		} else {
			fieldDisplayValue = getFieldName(errorDetail.field);
			errorMsg = intl.t('fs.validation.invalid_value', { property: fieldDisplayValue });
		}
	}

	return errorMsg;
}

/*
 * fn handleFormSubmitFailure (subset of handleTicketFormSubmitFailure fn) - Handles 500, 403, 400 API errors.
 *
 * param flashMessages - service
 * param intl - service
 * param errorResponse - contains array of API errors
 * param formFieldsHash - form fields in hash format 
 * 
 * Note: Used for handling form submit API errors in task, time entry forms in details page.
*/
const handleFormSubmitFailure = function(flashMessages, intl, errorResponse, formFieldsHash = {}) {
	// Clear older flash messages in the page.
	flashMessages.clearMessages();

	let error = errorResponse?.errors ? errorResponse.errors[0] : {};
	let { status, detail = {}, title } = error;
	let { field, code } = detail; // { code, description, message }

	if (code === 'violated_business_rules') {
		let errorMsg = constructBusinessRuleErrorMessage(detail, intl, formFieldsHash);
		flashMessages.danger(errorMsg, { destroyOnClick: false, sticky: true });
	} else if (status === HTTP_STATUS_CODES.Forbidden.toString()) {
		flashMessages.danger(intl.t('fs.errors.invalid_privilege'));
	} else if (isPresent(error) && title && field) {
		handleInvalidValueError(errorResponse, formFieldsHash, intl, flashMessages);
	} else {
		flashMessages.danger(intl.t('fs.errors.something_went_wrong'));
	}
}

function handleInvalidValueError(errorResponse, formFieldsHash, intl, flashMessages) {
	let getFieldName = (field) => {
		return (field in formFieldsHash) ? formFieldsHash[field].label : (`cf_${field}` in formFieldsHash ? formFieldsHash[`cf_${field}`].label: capitalize(field?.split('_').join(' ')));
	}

	// Invalid value could be submitted for one or more fields at a time.
	// If multiple fields have invalid value, list of fields will be listed down in error toaster
	let errorMsg = getErrorToasterMessage(errorResponse.errors, getFieldName, intl);
	let flashMessageOptions = { destroyOnClick: false, sticky: true };
	if(errorResponse.errors.length > 1){
		flashMessageOptions['htmlSafe'] = true
	} 
	flashMessages.danger(errorMsg, flashMessageOptions);
}

const handleLifecycleRulesError = function(errorResponse, flashMessages, intl, changeLifecycleNavigation = {}, moduleName) {
	flashMessages.clearMessages();
	
	let errorHash = errorResponse.errors[0].detail.description;
	if (!isObjectEmpty(errorHash)) {
		let messagesList = [];
		Object.entries(errorHash).forEach(([key, value]) => {
			// custom planning has prefix 'cfp'
			if (DEFAULT_PLANNING_FIELDS.includes(key) || key.startsWith('cfp')) {
				key = 'planning_fields';
			}

			if (LIFECYCLE_ERROR_MESSAGE_NAV_KEYS.includes(key)) {
				messagesList.push({
					link: {
						text: value,
						action: changeLifecycleNavigation?.bind(this, key)
					}
				});
			} else {
				messagesList.push({
					text: value
				})
			}
		});

		flashMessages.danger({text: intl.t(`fs.${moduleName}s.errors.violated_change_lifecycle`)}, 
		{
			messages: messagesList,
			renderAsList: true,
			destroyOnClick: false,
			classForLi: 'bullet',
			htmlSafe: true,
			sticky: true
		});
	}
}

const insertAtCursorFroala = (editor, content)=>{
	if(editor && content){
		editor.selection.restore();
		editor.html.insert(content);
		editor.undo.saveStep();
	}
 }

 const insertAtCursor = (element, text) => {
	//getting the cursor start and end position
	const oldCursorPosStart = element.selectionStart;
	const oldCursorPosEnd = element.selectionEnd;
	// replacing the placeholder text if any text is selected.Otherwise, adding placeholder content
	element.setRangeText(text, oldCursorPosStart, oldCursorPosEnd);
	//Setting the cursor position after update
	const textBeforeSelection = element.value.substring(0, oldCursorPosStart);
	const newCursorPos = (textBeforeSelection + text).length;
	element.setSelectionRange(newCursorPos, newCursorPos);

	//focusing the input again
	element.focus();
	//If there any change events are present on the elemwnt, It will trigger those
	element.dispatchEvent(new Event('change'));
}

const handleElementFocus = (placeholderEligibleFields = [], event) => {
	// will remove .current-placeholder-target class in previously placeholder eligible elements
	placeholderEligibleFields.forEach(el=>{
		el.classList.remove('current-placeholder-target');
	})
	// will add .current-placeholder-target class in currently focused placeholder eligible element
	event?.target.classList.add('current-placeholder-target');
}

const getAttrOptions = fieldItem => {
	window.strategyUtils?.registerStrategy('IS_LOCATION_AUTOCOMPLETE', {
		msp: true,
		itsm: false
	});
	if (fieldItem.inputType?.includes('date')) {
		return {
			...ATTR_MAP[fieldItem.type].options,
			dateOnly: fieldItem.fieldOptions.date_only
		}
	}
	if (fieldItem.isLocationField) {
		const isLocationAutocomplete = window.strategyUtils?.getStrategy('IS_LOCATION_AUTOCOMPLETE') ?? false;
		const optionMap = {...ATTR_MAP[fieldItem.type].options};
		if(!isLocationAutocomplete) {
			optionMap.optionLabelPath = 'name';
		}
		return optionMap;
	}
	return ATTR_MAP[fieldItem.type].options;
}

const getAttrObj = (fields, useItilAttachments = false) => {
	let fieldObj = {};
	fields.forEach((item) => {
		if (item.type === INPUT_TYPE_MAP.file) {
			fieldObj[item.name] = useItilAttachments ? hasMany('itil-attachment') : hasMany('attachment');
		} else {
			fieldObj[item.name] = ATTR_MAP[item.type] ? attr(ATTR_MAP[item.type].name, getAttrOptions(item)) : attr('string');
		}
	});
	return fieldObj;
}

const isSourceField = field => {
	return field.type === INPUT_TYPE_MAP.lookup_bigint || field.type === INPUT_TYPE_MAP.multi_lookup;
}

const getSupportedFileTypes = field => {
	const supportedFileTypes = JSON.parse(field?.fieldOptions?.formserv_accepted_file_types || field?.fieldOptions?.allowed_file_types);
	const normalizedFileTypes = supportedFileTypes.map(function (ext) {
		const trimmed = ext.trim();
		const withDot = trimmed.startsWith('.') ? trimmed : `.${trimmed}`;
		return withDot.toLowerCase();
	});
	// Same format often uses .jpg; allow it when the form only lists .jpeg.
	if (normalizedFileTypes.includes(JPEG_FILE_EXTENSION) && !normalizedFileTypes.includes(JPG_FILE_EXTENSION)) {
		normalizedFileTypes.push(JPG_FILE_EXTENSION);
	}
	return normalizedFileTypes.join(',');
}

const hasValidationError = function (
  file,
  attachments,
  field,
  fieldSize,
  supportedFileTypes
) {
  const extension = getFileExtension(file.contentFileName);
  const maxFilesAllowed = field?.fieldOptions?.max_attachment_limit;

  return (
    fieldSize > FILE_SIZE_40_MB_LIMIT ||
    file.contentFileSize > DEFAULT_FILE_SIZE_LIMIT ||
    (supportedFileTypes.length && !supportedFileTypes.includes(extension)) ||
    attachments.length > maxFilesAllowed
  );
}

const createOrReuseFile = function(store, options, attachments) {
	
  if (options.failed) {
    return options; // retry flow
  }

  const camelizedOptions = Object.keys(options).reduce((acc, key) => {
			acc[camelize(key)] = options[key];
			return acc;
        }, {});
  const file = store.createRecord('attachment', camelizedOptions);

  attachments.pushObject(file);
  return file;
}
const uploadFile = async function(file, currentAttachments, updateCustomAttachProgress, fieldName, flashMessages, intl) {
  try {
    file.set('uploadOnProgress', true);

	updateCustomAttachProgress?.(fieldName, true);

    await file.save();

    file.set('failed', false);
  } catch (e) {
    file.set('failed', true);
		if (e.errors?.length && e.errors[0].detail?.code === 'invalid_value') {
			flashMessages.danger(intl.t('fs.form.attachfile.atachment_invalid_error'));
			file.set('securityError', true);
		}
	} finally {
		file.set('uploadOnProgress', false);
		let attachmentsInprogress = !!currentAttachments.filterBy('uploadOnProgress', true).length;
		updateCustomAttachProgress?.(fieldName, attachmentsInprogress);
	}
}
const onFileUpload = async function({store, field, options, model, supportedFileTypes, customFieldPrefix, updateCustomAttachProgress, flashMessages, intl}) {
	
	// Reset input value to null to resolve the issue of not being able to upload same file again
	options.event.target.value = null;
	
	const fieldName = `${customFieldPrefix}${field.name}`;
	const currentAttachments = model.get(fieldName) || A([]);
	let file = createOrReuseFile(store, options, currentAttachments);
	let fieldSize = currentAttachments.reduce((total, attachment) => total + (attachment.contentFileSize || 0), 0);
	const hasError = hasValidationError(file, currentAttachments, field, fieldSize, supportedFileTypes);

	if (hasError) {
		file.set('limitError', true);
		field.set('fieldOptions.forceShowFieldError', true);
	} else {
		uploadFile(file, currentAttachments, updateCustomAttachProgress, field.name, flashMessages, intl);
	}
}

const onFileRemove = function({file, model, customFieldPrefix, intl, flashMessages, field, updateCustomAttachProgress, supportedFileTypes}) {
	const currentAttachments = model.get(`${customFieldPrefix}${field.name}`);
	currentAttachments.removeObject(file);
	let attachmentsInprogress = !!currentAttachments.filterBy('uploadOnProgress', true).length;
	updateCustomAttachProgress?.(field.name, attachmentsInprogress);
	file.set('deleted', true);
	file.deleteRecord();

	// show the success message only if the file is uploaded successfully and not having any limit errors and reupload the file if there are more files in the queue
	// not calling delete API for files which are upload inprogress since from BE the draft data will be cleaned up after some time
	if(!file.securityError && !file.limitError && !file.uploadOnProgress) {
		 file.save().then(() => {
            flashMessages.success(intl.t('fs.form.attachfile.delete_success_message'));
            const maxFilesAllowed = field?.fieldOptions?.max_attachment_limit;
            let firstFilePostLimit = currentAttachments.objectAt(maxFilesAllowed-1);
            if(firstFilePostLimit && firstFilePostLimit.limitError && currentAttachments.length >= maxFilesAllowed) {
							let fieldSize = currentAttachments.reduce((total, attachment) => total + (attachment.contentFileSize || 0), 0);
							const hasError = hasValidationError(firstFilePostLimit, currentAttachments, field, fieldSize, supportedFileTypes);
							if (!hasError) {
								firstFilePostLimit.set('limitError', false);
								field.set('fieldOptions.forceShowFieldError', false);
								uploadFile(firstFilePostLimit, currentAttachments, updateCustomAttachProgress, field.name, flashMessages, intl);
							}
            }
        }).catch(() => {
            file.set('deleted', false);
            flashMessages.danger(intl.t('fs.errors.something_went_wrong'));
        }); 
	}     
}

function setAttachmentFieldProperties({store, intl, field, model, customFieldPrefix, flashMessages, updateCustomAttachProgress}) {
	const supportedFileTypes = getSupportedFileTypes(field).length ? getSupportedFileTypes(field) : [];
	field.setProperties({
		'fieldOptions.svgImage': svgJar.compute(['attachment'], {
			width: 16,
			height: 16
		}).string,
		'fieldOptions.filePreviewComponentPath': 'ui-components/uploaded-file-preview',
		'accept': supportedFileTypes,
		'fieldOptions.loaderComponentPath': 'app-components/loading-spinner',
		'fieldOptions.onRemove': (options) => onFileRemove({file:options, model, customFieldPrefix, intl, flashMessages,  field, updateCustomAttachProgress, supportedFileTypes}),
		'fieldOptions.onFileUpload': (options) => onFileUpload({store,field, options, model, supportedFileTypes, customFieldPrefix, updateCustomAttachProgress, flashMessages, intl}),
		'fieldOptions.uploadButtonText': intl.t('fs.form.attachfile.title'),
		'fieldOptions.description': intl.t('fs.form.attachfile.description'),
		'fieldOptions.multiple': true,
		'fieldOptions.loadingPropertyName': 'isLoading',
		'fieldOptions.forceShowFieldError': false,
		'fieldOptions.hint': JSON.parse(field.fieldOptions.allowed_file_types),
		'fieldOptions.hintPosition': 'bottom',
		'fieldOptions.hintComponent': 'ui-components/attachment-hint',
		'fieldOptions.fileSizeLimit': DEFAULT_FILE_SIZE_LIMIT,
		'fieldOptions.fieldSizeLimit': FILE_SIZE_40_MB_LIMIT,
		'fieldOptions.attachmentValidationMessageKeys': {
			fileSizeLimitError: 'fs.validation.sr_attachment_validation.file_size_limit',
			fieldSizeLimitError: 'fs.validation.sr_attachment_validation.field_size_limit',
            invalidTypeError: 'fs.validation.sr_attachment_validation.invalid_format_error',
            maxFilesError: 'fs.validation.sr_attachment_validation.count'
        }
	});
}

/**
 * Configures hint format for SR form fields.
 * Maps field names to the custom hint component
 * 
 * @param {Array} fields - Array of field schema objects
 */
function getFieldNameToHintComponentMap(fields) {
	const map = {};
	if(fields) {
		parseFieldsRecursive(fields, (field) => {
			if (field?.type === INPUT_TYPE_MAP.file && field?.name) {
				map[field.name] = 'ui-components/attachment-hint';
			} else {
				map[field.name] = 'ui-components/form-fields/form-hint';
				set(field, 'hint', field.fieldOptions?.help_text);
				if (field.fieldOptions) {
					set(field.fieldOptions, 'hintPosition', 'bottom');
				}
			}
		});
	}
	return map;
}

/**
 * Dispatches a formula-trigger CustomEvent for a specific field.
 * DynamicFormFor listens for this event to re-evaluate formula fields.
 * When fieldComponent and previousValue are provided, nested (section) formula evaluations are triggered correctly.
 *
 * @param {String} formId - The form ID (e.g., 'sr-form-123')
 * @param {Object} model - The model object (e.g., serviceRequest)
 * @param {String} propertyName - Full property path (e.g., 'customField.sr_text_field')
 * @param {*} value - The new field value
 * @param {Object} [fieldComponent] - Optional field component (for nested formula triggers)
 * @param {*} [previousValue] - Optional previous value (for section/dependent choice changes)
 * @param {Object} [schema] - Optional field schema when fieldComponent is not available (e.g. copyParentToChild); must have .fields, .getChoices, .fieldOptions for nested formulas
 */
function dispatchFormulaTrigger(formId, model, propertyName, value, schema, previousValue) {
	const event = new CustomEvent(`formula-trigger:${formId}`, {
		bubbles: true,
		detail: { object: model, propertyName, value, schema, previousValue }
	});
	document.dispatchEvent(event);
}

/**
 * Clears server-side validation error(s) for a field on a form's model via DynamicFormFor's listener
 * Uses resetFieldServerError + dependency mapping when the form is mounted.
 *
 * @param {String} formId - e.g. sr-form-${itemId} for bundle child items
 * @param {Object} object - Model that owns serverErrors (child item: customField fragment)
 * @param {String} propertyName - Field name key in serverErrors
 */
function dispatchClearFieldServerError({fields, formId, object, isChildItem = false}) {
	if(fields.length) {
		fields.forEach(({ fieldName, itemId,  model})=> {
			object  = object || model;
			formId = formId || `sr-form-${itemId}`;
			const propertyName = isChildItem ? fieldName : `customField.${fieldName}`;
			if(object && formId && propertyName) {
				const event = new CustomEvent(`clear-field-server-error:${formId}`, {
					bubbles: true,
					detail: { object, propertyName }
				});
				document.dispatchEvent(event);
			}
		})
	}	

}

export { 
	parseFieldsRecursive,
	setupFieldSchemaMap,
	focusOnErrorField,
	handleFormSubmitFailure,
	getErrorToasterMessage,
	handleLifecycleRulesError,
	insertAtCursorFroala,
	insertAtCursor,
	handleElementFocus,
	getAttrObj,
	isSourceField,
	getSupportedFileTypes,
	setAttachmentFieldProperties,
	getFieldNameToHintComponentMap,
	dispatchFormulaTrigger,
	dispatchClearFieldServerError
};
