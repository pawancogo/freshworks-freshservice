import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { isEmpty } from '@ember/utils';

/**
 * FS Number Field Validation
 * 
 * Browser limitation to handle only upto 16 digits (2^?) [Limitation over Just In Compilers used by modern browsers]
 * Our Backend DB supports upto 9223372036854775807 (18 digits) [MySql int limitation] 
 * 
 * This gap will be minimum when we treat number field as text field in browser and validate the number field using RegExp
 * 
 */

const NUMBER_FIELD_REGEX = /^-?(\d){1,19}$/;

@classic
export default class NumberFieldValidator extends BaseValidator {
  validate(value, options) {

    if (options.allowBlank && isEmpty(value)) {
      return true;
    }

    // Convert to string if value is a number (e.g., from formula field evaluation)
    if (typeof value === 'number') {
      value = String(value);
    }

    if (!NUMBER_FIELD_REGEX.test(value.trim())) {
      if(value.replace('-','').length > 19) {
        let greaterOrLess = (value[0] === "-") ? 'greater_than_or_equal_to' : 'less_than_or_equal_to';
        return this.createErrorMessage(`validation.number_field.${greaterOrLess}`, value, options);
      }

      return this.createErrorMessage('validation.number_field.not_a_number', value, options);
    }

    return true;
  }
}
