import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';

/**
 * ServerValidator - Custom Ember CP Validations validator
 *
 * Purpose:
 *  Integrates server-side validation errors into Ember CP Validations.
 *  Useful for scenarios where the backend returns field-specific validation
 *  errors after form submission, and you want to reflect those errors on the form.
 *
 * Usage Example:
 * 
 * import { buildValidations } from 'ember-cp-validations';
 * import ServerValidator from 'path/to/server-validator';
 * 
 * const Validations = buildValidations({
 *   email: [
 *     validator('server-errors')
 *   ]
 * });
 * 
 * @class ServerValidator
 * @extends BaseValidator
 */

@classic
export default class ServerValidator extends BaseValidator {
	validate(value, options, model, attribute) {
		let serverErrors = model.serverErrors || {};
		if (serverErrors[attribute]) {
			return serverErrors[attribute];
		}
		return true; // no server error, pass validation
	}
}
