import classic from 'ember-classic-decorator';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import BaseValidator from 'ember-cp-validations/validators/base';

const messageKeys = {
	'min_total_length'  : 'fs.validation.custom_array_length_validation.min_total_length',
	'max_total_length'  : 'fs.validation.custom_array_length_validation.max_total_length',
	'element_min_length': 'fs.validation.custom_array_length_validation.element_min_length',
	'element_max_length': 'fs.validation.custom_array_length_validation.element_max_length',
	'max_requester_count': 'fs.common.module_views.max_requesters'
};

@classic
export default class CustomArrayLengthValidator extends BaseValidator {
	@service intl;

	setErrorMessage(key, value, attr, messageKey = '') {
		if(messageKey) return this.intl.t(messageKey);

		let options = { attr_name: attr };
		options[key] = value;
		return this.intl.t(messageKeys[key], options);
	}

	validate(value, options, model, attribute) {

		const attr = options.attributeName || attribute;
		const arr = model.get(attr) || [];
		const messageKey = options.messageKey;

		if (isPresent(options.minLength) && arr.length < options.minLength) {
			return this.setErrorMessage('min_total_length', options.minLength < 0 ? 0 : options.minLength, attr, messageKey);
		}

		if (isPresent(options.maxLength) && arr.length > options.maxLength) {
			let maxLength = (attr === 'requester_id') ? 'max_requester_count' : 'max_total_length';
			return this.setErrorMessage(maxLength, options.maxLength < 0 ? 0 : options.maxLength, attr, messageKey);
		}

		// validation is called again after serialisation resulting in a flat string array
		const items = arr.map(item => item.value || item);
		const tooSmall = (element) => element.length < options.eleMinLength;
		const tooBig = (element) => element.length > options.eleMaxLength;

		if (isPresent(options.eleMinLength) && items.some(tooSmall)) {
			return this.setErrorMessage('element_min_length', options.eleMinLength, attr, messageKey);
		}

		if (isPresent(options.eleMaxLength) && items.some(tooBig)) {
			return this.setErrorMessage('element_max_length', options.eleMaxLength, attr, messageKey);
		}

		return true;
	}
}
