import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';

@classic
export default class AdditionalInfoRuleValidator extends BaseValidator {
	validate(value, options, model, attribute) {
		let isValid = true;
		// Validate only for AdditionalInfo Attribute
		if (model.get('property') === 'additional_info') {
			let fieldNameArr = model.get(attribute).map(function(item){ return item.property });
			let hasDuplicate = fieldNameArr.some(function(item, idx){ 
				return fieldNameArr.indexOf(item) != idx;
			});
			// Checking the field names having duplicates
		if(hasDuplicate){
			isValid = false;
		}
			// Checking for empty values
		if(isValid){
			isValid = model.get(attribute).every(condition => condition.property && condition.value && condition.value.length);
		}
	}
		return isValid || this.createErrorMessage('additionalInfoRuleValidator', value, options);
	}
}
