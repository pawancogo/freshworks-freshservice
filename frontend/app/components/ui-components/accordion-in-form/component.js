import Component from '@glimmer/component';

import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { getOwner } from "@ember/application";
import { validator, buildValidations } from 'ember-cp-validations';

import EmberObject from 'freshservice/Class/ember-object';

/**
 * @param model<EmberObject>
 */
export default class AccordionInForm extends Component {
	accordionValidationRef = null;

	@service intl;
	@service currentUser;

	@reads('args.model') model;
	@reads('args.propertyName') accordionName;
	@reads('args.formScope.showErrorMessage') showErrorMessage;
	@reads('args.schema') formSchema;
	@reads('args.schema.fieldOptions') fieldOptions;

	constructor() {
		super(...arguments);
		if(this.fieldOptions.validationFields?.length) {
			this.createValidationForAccordion(this.fieldOptions.validationFields);
		}
	}

	get showError() {
		return this.showErrorMessage && this.accordionValidationRef?.validations.isInvalid;
	}

	createValidationForAccordion(properties) {
		this.accordionValidationRef = EmberObject.extend({})
			.reopen(buildValidations({
				allFields: validator('inline', {
					properties,
					model: this.model,
					intl: this.intl,
					dependentKeys: properties.map(prop => `model.model.validations.attrs.${prop}.isValid`),
					validate(value, options) {
						const isValid = options.properties
							.every(prop => options.model.validations.attrs.get(prop)?.isValid);
						return isValid ? true : (options.messageKey || options.intl.t('fs.validation.fields_error'));
					}
				})
			}))
			.create(getOwner(this).ownerInjection())
			.reopen({
				model: this.model
			});
	}
}
