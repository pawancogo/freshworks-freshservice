import { buildValidations, validator } from 'ember-cp-validations';
import { reads } from '@ember/object/computed';
import { COLOR_REGEX, URL_REGEX, STATUS_PAGE_IMAGE_SUPPORTED_TYPES } from 'freshservice/constants/admin/status-page/common';

import { EMAIL_REGEX } from 'freshservice/constants/app-constants';

const _mapValidator = (validatorString) => {
  return STATUS_PAGE_APP_VALIDATIONS[validatorString]();
}

const STATUS_PAGE_APP_VALIDATIONS = {
	MAX_LENGTH: (maxLength = 255) => validator('length', {
    max: maxLength
  }),
	MAX_LENGTH_1000: () => validator('length', {
    max: 1000
  }),
	PRESENCE: () => validator('presence', true),
	HAS_MANY: () => validator('has-many'),
	URL: () => validator('format', {
		messageKey: 'fs.validation.invalid_link',
		allowBlank: true,
		type: 'url',
		regex: URL_REGEX
	}),
	PHONE: () => validator('phone-validator',{
		attributeName: 'settings.support'
	}),
	COLOR: () => validator('format', {
		messageKey: 'fs.validation.invalid_color',
		ignoreBlank: true,
		regex: COLOR_REGEX
	}),
	ATTACHMENT: () => validator('attachment', {
		supportedTypes: STATUS_PAGE_IMAGE_SUPPORTED_TYPES,
		sizeLimit: 5 * 1024 * 1024, // 5 MB
		messageKeys: {
			invalidTypeError: 'fs.validation.invalid_image_format'
		}
	})
}

const populateValidations = (fields, VALIDATIONS_FIELD_MAP, validationJSON = {}) => {
	fields?.forEach(field => {

		const fieldClass = field.fieldClass;
		const fieldToValidate = field.name;
		let fieldNameWithFieldClass = field.name;

    // if fieldClass exists
		if(fieldClass) {
			fieldNameWithFieldClass = `${fieldClass}.${fieldNameWithFieldClass}`;

			const validatorArray = VALIDATIONS_FIELD_MAP[fieldToValidate];

			if(validatorArray?.length > 1) {
				const validators = validatorArray.map(_mapValidator);
				validationJSON[fieldNameWithFieldClass] = {validators};
			} else if (validatorArray?.length === 1) {
				validationJSON[fieldNameWithFieldClass] = _mapValidator(validatorArray[0]);
			}
		}

		if(field.inputType === 'render-component' || field.inputType === 'nested-section') {
			return populateValidations(field.fields, VALIDATIONS_FIELD_MAP, validationJSON);
		}
	});

	return validationJSON;
}

// Common reusable validator builder
const buildEndedAtValidations = (messageKeys, options = {}) => {
  const { includeOnOrBeforeNow = false } = options;

	const validators = [
		validator('presence', true),
		validator('iso-date', {
			onOrAfter: reads('model.startedAt'),
			precision: 'time',
			getMessageKey: (type) => {
				if (type === 'onOrAfter') {
					return messageKeys.onOrAfter;
				}
			}
		})
	];

  if (includeOnOrBeforeNow) {
    validators.push(
      validator('iso-date', {
				onOrBefore: 'now',
				precision: 'time',
				buffer: 0, // No buffer - reject even 1 minute future time
				getMessageKey: (type) => {
					if (type === 'onOrBefore') {
						return messageKeys.onOrBefore;
					}
				}
			}),
    );
  }

  return buildValidations({
    endedAt: validators
  });
};

// Keep the original function name for incident validations
const getStatusIncidentEndedAtValidations = (messageKeys) => {
  return buildEndedAtValidations(messageKeys, { includeOnOrBeforeNow: true });
};

// Similarly, for maintenance validations
const getStatusMaintenanceEndedAtValidations = (messageKeys) => {
  return buildEndedAtValidations(messageKeys, { includeOnOrBeforeNow: true });
};

const getReplyToEmailValidations = () => {
	return buildValidations({
		'settings.reply_email.draft_email': [
			validator('presence', {
				presence: true,
				messageKey: 'fs.validation.field_required'
			}),
			validator('custom-email', {
				type: 'email',
				regex: EMAIL_REGEX
			}),
		]
	})
}

export {
  populateValidations,
	STATUS_PAGE_APP_VALIDATIONS,
	getReplyToEmailValidations,
	getStatusIncidentEndedAtValidations,
	getStatusMaintenanceEndedAtValidations
}
