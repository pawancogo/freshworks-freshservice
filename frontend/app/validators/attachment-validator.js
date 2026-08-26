import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { isPresent } from '@ember/utils';

@classic
export default class AttachmentValidator extends BaseValidator {
	validate(value, options, model, attribute) {

		const attr = options.attributeName || attribute;
		const arr = model.get(attr) || [];

		let isAttachmentAvailable = (arr.length > 0);

		if(!isAttachmentAvailable && isPresent(options.cloudAttachmentAttributeName)) {
			isAttachmentAvailable = (model.get(options.cloudAttachmentAttributeName).length > 0);
		}

		return isAttachmentAvailable || this.createErrorMessage('empty', value, options);
	}
}
