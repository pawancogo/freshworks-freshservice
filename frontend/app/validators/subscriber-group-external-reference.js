import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { getOwner } from '@ember/application';

/**
 * New subscriber-group rows must resolve to a selectable group ({ id }). Schema `required`
 * alone does not run through ember-cp-validations; this keeps save aligned with subscriber email validation.
 */
@classic
export default class SubscriberGroupExternalReferenceValidator extends BaseValidator {
	validate(_value, _options, model) {
		if (!model.isNew) {
			return true;
		}

		const ref = model.externalReference;
		const id = ref?.id;
		const hasSelection =
			id !== undefined && id !== null && String(id).trim() !== '';

		if (hasSelection) {
			return true;
		}

		const intl = getOwner(this)?.lookup('service:intl');
		const key = 'fs.status_page.subscribers.new.validation.group_required';
		return typeof intl?.t === 'function' ? intl.t(key) : key;
	}
}
