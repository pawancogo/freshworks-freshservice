import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

/**
 * FS Domain Validation
 * 
 * Allows only aplha numeric and hyphen(-) values
 * should not start or end with hyphen(-)
 *  
 */
const DOMAIN_REGEX = /^[A-Za-z0-9][A-Za-z0-9-]*[A-Za-z0-9]$/;

@classic
export default class DomainValidator extends BaseValidator {
	@service intl;

	validate(value, options) {
    if (!DOMAIN_REGEX.test(value.trim())) {
      return this.intl.t(options.messageKey || 'fs.validation.invalid_domain_format');
    }
		return true;
	}
}
