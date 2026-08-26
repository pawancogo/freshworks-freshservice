import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

import { WILDCARD_EMAIL_DOMAIN_REGEX } from 'freshservice/constants/common/regex';

/**
 * Validates an array of domain strings: min/max length and per-element format.
 * Format and max length always run; min length runs when the resolved minimum is greater than 0.
 * Returns translated messages via intl (same pattern as domain-validator).
 *
 * @param {number|Function} [options.minLength] - Required minimum array length, or `(model) => number`
 *   (e.g. return 1 when access is restricted, 0 otherwise).
 * @param {number} [options.maxLength] - Maximum allowed array length.
 * @param {RegExp} [options.domainRegex] - Pattern for each domain (default: WILDCARD_EMAIL_DOMAIN_REGEX).
 * @param {Object} [options.messageKeys] - I18n keys: { required, invalidFormat, maxLimit }.
 * @param {string} [options.domainsLabel] - Translated label for the field (used in maxLimit message as attr_name).
 * @param {string} [options.domainsLabelKey] - I18n key for the label; translated at validation time if domainsLabel is not set.
 */
@classic
export default class DomainsListValidator extends BaseValidator {
	@service intl;

	_attrNameForLengthMessage(options, attribute, count) {
		return options.domainsLabelKey
			? this.intl.t(options.domainsLabelKey, { count })
			: (options.domainsLabel ?? attribute);
	}

	validate(value, options, model, attribute) {
		const domains = Array.isArray(value) ? value : [];
		const minLengthSource = options.minLength;
		const requiredMinLength =
			typeof minLengthSource === 'function' ? minLengthSource(model) : minLengthSource;
		const maxLength = options.maxLength;
		const domainPattern = options.domainRegex ?? WILDCARD_EMAIL_DOMAIN_REGEX;
		const errorKeys = options.messageKeys ?? {};

		if (requiredMinLength != null && requiredMinLength > 0 && domains.length < requiredMinLength) {
			return this.intl.t(
				errorKeys.minLimit ?? 'fs.validation.custom_array_length_validation.min_total_length',
				{
					min_total_length: requiredMinLength,
					attr_name: this._attrNameForLengthMessage(options, attribute, requiredMinLength)
				}
			);
		}
		if (maxLength != null && domains.length > maxLength) {
			return this.intl.t(
				errorKeys.maxLimit ?? 'fs.validation.custom_array_length_validation.max_total_length',
				{
					max_total_length: maxLength,
					attr_name: this._attrNameForLengthMessage(options, attribute, maxLength)
				}
			);
		}
		if (domains.some((domain) => !domainPattern.test(String(domain ?? '').trim()))) {
			return this.intl.t(errorKeys.invalidFormat ?? 'fs.validation.invalid_domain_format');
		}

		return true;
	}
}
