import { validator } from 'ember-cp-validations';
import { getFroalaEditorContent } from 'freshservice/utils/common';
import { getSupportedFileTypes } from 'freshservice/utils/form-field-utils/common';
import { URL_REGEX, EMAIL_VALIDATION_REGEX } from '../app-constants';

const TEXT_FIELD_MAX_LENGTH = 255;

const COMMON_FIELDS_VALIDATORS = {
  'url-field': () => validator('format', {
		messageKey: 'fs.validation.invalid_url_format',
		allowBlank: true,
		type: 'url',
		regex: URL_REGEX
	}),
	'number-field': (allowBlank = true, gte = -999999999, lte = 999999999, integer) => validator('number', {
		allowBlank: allowBlank,
		allowNone: allowBlank,
		allowString: true,
		gte: gte,
		lte: lte,
		integer: integer, // Only allow integer values
		message(type, value, obj ) {
			switch(type) {
				case 'lessThanOrEqualTo':
					if (obj.lte === 9223372036854775807) {
						obj.messageKey = 'fs.validation.number_field.less_than_or_equal_to';
					}
					break;
				case 'greaterThanOrEqualTo':
					if (obj.gte === -9223372036854775808) {
						obj.messageKey = 'fs.validation.number_field.greater_than_or_equal_to';
					}
					break;
				case 'notANumber':
				case 'notAnInteger':
					obj.messageKey = 'fs.validation.number_field.not_a_number';
					break;
			}
		}
	}),
	'decimal-field': (allowBlank = false) => validator('decimal', {
		allowBlank: allowBlank,
	}),
	'checkbox-field': () => validator('inclusion', {
		messageKey: 'fs.validation.required',
		allowBlank: false,
		in: [true]
	}),
	'textarea-field': field => validator('length', {
		max: field.maxChar,
		messageKey: 'fs.validation.max_length_mini',
		disabled: !field.isMiniPara
	}),
	'text-field': () => validator('length', {
		max: TEXT_FIELD_MAX_LENGTH
	}),
	'default-length': () => validator('length', {
		max: 255
	}),
	'rich-text-field-length': () => validator('length', {
		max: 1048576,
		messageKey: 'fs.validation.rich_text_field_content_limit_exceeded',
		value(model, attribute) {
			let value = model.get(attribute);
			if (value) {
				return getFroalaEditorContent(value.toString());
			}
			return value;
		}
	}),
	'number-text-field': (allowBlank = true) => validator('number-text', {
		allowBlank: allowBlank
	}),
	'email-field': (allowBlank = true, field) => validator('custom-email', {
		type: 'email',
		allowBlank: allowBlank,
		regex: EMAIL_VALIDATION_REGEX,
		multiple: field?.fieldOptions?.multiple
	}),
	'file-field': (field) => validator('attachment-field', {
		supportedTypes: getSupportedFileTypes(field),
		maxFileCount: field?.fieldOptions?.formserv_maximum_number_of_files || field?.fieldOptions?.max_attachment_limit,
		messageKeys: field?.fieldOptions?.attachmentValidationMessageKeys,
		fileSizeLimit: field?.fieldOptions?.fileSizeLimit,
		fieldSizeLimit: field?.fieldOptions?.fieldSizeLimit
	}),
	'default': (field) => validator('presence', {
		messageKey: 'fs.validation.required',
		ignoreBlank: true,
		presence: true,
		value(model, attribute) {
			if (field?.fieldOptions?.richText) {
				let value =  model.get(attribute);
				if (value) {
					return getFroalaEditorContent(value.toString());
				}
				return value;
			}
			return model.get(attribute);
		}
	}),
	'server-errors': () => {
		return validator('server-errors', {
			dependentKeys: [`model.serverErrors`]
		});
	},
	
};

export { COMMON_FIELDS_VALIDATORS };
