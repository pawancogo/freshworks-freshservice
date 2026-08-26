import { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';

import Category from 'freshservice/models/category';

const Validations = buildValidations({
	workspaceId: validator('presence', {
		presence: true,
		disabled: true // This is disabled because the field is readOnly in msp accounts
	}),
});

export default class MSPCategory extends Category.extend(Validations) {
	@attr('number', {
		readOnly: true
	}) workspaceId;
}
