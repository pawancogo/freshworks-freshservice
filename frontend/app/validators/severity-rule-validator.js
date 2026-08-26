import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';

@classic
export default class SeverityRuleValidator extends BaseValidator {

	validate(value, options, model, attribute) {
		let isValid = true;

		// Validate only for Severity Attribute
		if (model.get('property') === 'severity') {

			model.get(attribute).forEach(condition => {

				// For Severity Values Presence ('ok', 'warning', 'critical', 'error')
				if (condition.property === 'severity') {
					isValid = !!(condition.value && condition.value.length);
				}

			});
		}

		return isValid || this.createErrorMessage('severityValidator', value, options);
	}
}
