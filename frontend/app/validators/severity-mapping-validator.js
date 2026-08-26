import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

const severityValues = A(['critical', 'error', 'warning', 'ok']);
const SEVERITY_OK = 'ok';
@classic
export default class SeverityMappingValidator extends BaseValidator {
	@service intl;

	validate(value, options, model) {
		// Default message
		let message = this.intl.t('fs.ams.admin.integration.validation.unique_values');

		let valid = true;

		severityValues
			.without(options.attributeName)
			.forEach(severity => {
				if(value !== null && model.get(severity) !== null) {
					if(value.filter(val => model.get(severity).includes(val)).length) {
						valid = false;
					}
				}
			});

			const hasDuplicate = value.some((element, index) => value.indexOf(element) !== index)
			if(hasDuplicate) {
				valid = false;
				message = this.intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.duplicate_field');
			} else if(options.attributeName === SEVERITY_OK && model.mandatoryFields[SEVERITY_OK] && (value === null || value.length === 0)) {
				valid = false;
				message = this.intl.t('fs.blank');
		}

		return valid || message;
	}
}
