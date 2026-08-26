import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

/**
 * FS Phone number Validation
 *
 * Allows only if both extension and phone numbers are present
 * Allows only if its valid phone number
 *
 */

const BASIC_PHONE_NUMBER_REGEX = /^\+[0-9]+$/;
@classic
export default class PhoneValidator extends BaseValidator {
	@service libphonenumber;

	validate(value, options, model, attribute) {
		const attr = options.attributeName || attribute;
		const contact = model.get(attr) || {};

		//If both phone number is present we have to proceed for further validation.
		if (contact.phone_number) {
			const contactNum = contact.phone_number;
			if(!BASIC_PHONE_NUMBER_REGEX.test(contactNum)) {
				return this.createErrorMessage('common.phone_number_validation_error.contains_special_character', value, options); 
			}
			try {
				// Parse the given phone number with extenstion to get the entire contact object.
				const phoneNumber = this.libphonenumber.parsePhoneNumberWithError(contactNum, contact.countryCode);
				if (this.libphonenumber.isPossiblePhoneNumber(phoneNumber.number)) {
					return true;
				}
				else {
					return this.createErrorMessage('common.phone_number_validation_error.not_valid', value, options);
				}
			}
			catch (error) {
				if (this.libphonenumber.isErrorInstanceOfParseError(error)) {
					return this.createErrorMessage('common.phone_number_validation_error.contains_special_character', value, options);
				}
				else {
					throw error;
				}
			}
		}
		return true;
	}
}
