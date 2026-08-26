import { get } from '@ember/object';
import BaseValidator from 'ember-cp-validations/validators/base';
import { EMAIL_VALIDATION_REGEX } from 'freshservice/constants/app-constants';

const MultiSelectFieldEmailValidator = BaseValidator.extend({
	validate(value, options, model, attribute) {
		const attr = options.attributeName || attribute;
		const emailsArr = get(model, attr) || [];

		let isValid = true;
		isValid = emailsArr.every(data => data && EMAIL_VALIDATION_REGEX.test(data.email || data.details));
		return isValid || this.createErrorMessage('multiSelectFieldEmailValidator', value, options);
	}
});

export default MultiSelectFieldEmailValidator;
