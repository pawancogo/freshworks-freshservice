import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

/**
 * IP Address Validation
 *
 * Must have 4 octets - x.x.x.x
 * Each octet must be between 0 to 255
 *
 */
const IP_ADDRESS_REGEX = /^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$/;

@classic
export default class IPAddressFormatValidator extends BaseValidator {
	@service intl;

	validate(value, options) {
		if (!IP_ADDRESS_REGEX.test(value?.trim())) {
			return this.intl.t(
				options.messageKey || 'fs.validation.invalid_ip_address'
			);
		}
		return true;
	}
}
