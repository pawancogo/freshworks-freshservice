import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';

@classic
export default class formatInObjectValidator extends BaseValidator {
	validate(value, options) {
		let isValid = true;

		// Assert mandatory params
		assert('pattern is missing to verify the regex format', isPresent(options.pattern));

		if (value)
			isValid = (value[options.param] && value[options.param].match(options.pattern)) ? true : false;

		return isValid || this.createErrorMessage('formatInObjectValidator', value, options);
	}
}
