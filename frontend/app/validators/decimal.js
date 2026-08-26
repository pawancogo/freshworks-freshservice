import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { isEmpty } from '@ember/utils';

/**
 * FS Decimal Validation
 *
 * Allows only upto 2 decimal points
 * Allows only upto 8 digits before decimal point
 * Allows only upto 10 digits on total
 * Allows upto 8 digits without decimal points
 *
 */
const NUMBER_REGEX = /^-?(\d)*(\.)?(\d){1,19}$/;

@classic
export default class DecimalValidator extends BaseValidator {
	validate(value, options) {

    if(options.allowBlank && isEmpty(value)) {
      return true;
    }

		value = value.toString();
    var val = value.split('.');
    if (!NUMBER_REGEX.test(value.trim()) || val[0].length > 8 || val.join('').length > 10) {
      return this.createErrorMessage('validation.invalid_decimal', value, options);
    }
    else if (val[1] && val[1].length > 2) {
      return this.createErrorMessage('validation.invalid_decimal', value, options);
    }

		return true;
	}
}
