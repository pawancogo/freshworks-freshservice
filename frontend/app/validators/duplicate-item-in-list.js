import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { inject as service } from '@ember/service';

@classic
class DuplicateItemInListValidator extends BaseValidator {
	@service intl;

	/**
	 * @param value Ember Object 
	 * @param options Object - validator options
   * propertyName -> name of the value's property based on which we identify duplicate item
   * messageKey -> translation path of the error message
   * listPath -> path of the list/array in which we have to identify duplicate item
   * itemTypePath -> property path of the item -> used to add custom condition to identify dulplicate item
	 * @returns {boolean|String}
	 */
	validate(value, options, model) {
		const { propertyName, messageKey, listPath, itemTypePath } = options;
		const list = model.get(listPath);

		const isDuplicateExist = list.some(
			(item) =>
				item !== model &&
				item.get(propertyName) === value &&
				(!itemTypePath || item[itemTypePath] === model[itemTypePath])
		);
		const error = messageKey
			? this.intl.t(messageKey)
			: this.intl.t('fs.validation.duplicate_item');
		return isDuplicateExist ? error : true;
	}
}

DuplicateItemInListValidator.reopenClass({
  getDependentsFor(attribute, options) {
    return [
      `model.${options.listPath}.@each`,
      `model.${options.propertyName}`
    ];
  }
});

export default DuplicateItemInListValidator;