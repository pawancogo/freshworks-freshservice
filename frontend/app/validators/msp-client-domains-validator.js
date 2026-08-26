import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

const NEW_DOMAIN_REGEX =
/^(?!:\/\/)(?!www\.)([a-zA-Z0-9-_]+\.)*[a-zA-Z0-9][a-zA-Z0-9-_]+\.[a-zA-Z]{2,11}?$/;

@classic
export default class MspClientDomainsValidator extends BaseValidator {
	@service intl;

	validate(value, options) {
		if (options.allowBlank && !value) {
			return true;
		}
		if (!Array.isArray(value)) {
			throw new Error('Value should be an array');
		}
		for (let domain of value) {
			const toTestValue = options.attrKey ? domain[options.attrKey] : domain;
			if (!NEW_DOMAIN_REGEX.test(toTestValue.trim())) {
				return this.intl.t(
					options.messageKey || 'fs.validation.invalid_domain_format'
				);
			}
		}
		return true;
	}
}
