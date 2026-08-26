
import DS from 'ember-data';
import { computed } from '@ember/object';
import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';
import { buildValidations, validator } from 'ember-cp-validations';
import { fragmentOwner } from 'ember-data-model-fragments/attributes';
import Fragment from 'ember-data-model-fragments/fragment';
import { reads } from 'macro-decorators';

import { REGEX_MATCH_GROUP_OPTIONS } from 'freshservice/constants/ams/monitoring-tools/form';
import { EMAIL_SOURCE_OPTIONS } from 'freshservice/constants/ams/monitoring-tools/form';
import { uuid } from 'freshservice/helpers/uuid';

const { attr } = DS;

const Validations = buildValidations({
	field_name: [
			validator('presence', {
			presence: true,
			disabled: computed('model.{source,regex,template}', function() {
				const {isAdditionalInfo, source, regex, template} = this.model;
				return !(isAdditionalInfo && (source || regex || template));
			})
		}),
		validator('inline', {
			validate(value, options, model) {
				const additionalInfoArr = model.payload_mappings.additional_info;
				if(additionalInfoArr.length === 1) return true;
				const fieldName = model.field_name;
				const duplicateObj = additionalInfoArr.find((addInfo) => {
					/**
				 * Action: Checks if addInfo is not equal to model and addInfo should have field_name property and it should not be already present.If present, return as true
				 *
				 * Reason : In additional info, By default, we are not populating the field_name.
				 * If we tries to add multiple additional info without giving any field name,
				 * we will get duplication error as it will try to check as undefined === undefined.
				 * To avoid that, we are checking whether addInfo.field_name is present or not? and comparing
				 */
					return addInfo !== model && addInfo.field_name && addInfo.field_name === fieldName;
				});
				return !duplicateObj || model.intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.duplicate_field');
			},
			disabled: computed('model.{source,regex,template,field_name}', function() {
				const {isAdditionalInfo, source, regex, template, field_name} = this.model;
				return !(isAdditionalInfo || (source || regex || template || field_name));
			})
		})
	],
	regex: [
		validator('presence', {
			presence: true,
			disabled: computed('model.{source,template,field_name}', function() {
				const {isAdditionalInfo, source, field_name, template} = this.model;
				return !(source || template || (isAdditionalInfo && field_name));
			})
		}),
		validator('inline', {
			validate(value, options, model) {
				return !model.hasRegexError || model.intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.regex_error');
			}
		})
	],
	source: validator('presence', {
		presence: true,
		disabled: computed('model.{regex,template,field_name}', function() {
			const {isAdditionalInfo, regex, field_name, template} = this.model;
			return !(regex || template || (isAdditionalInfo && field_name));
		})
	}),
	template: validator('presence', {
		presence: true,
		disabled: computed('model.{source,regex,field_name}', function() {
			const {isAdditionalInfo, regex, field_name, source} = this.model;
			return !(source || regex || (isAdditionalInfo && field_name));
		})
	}),
});

export default class IntegrationPayloadMapFragment extends Fragment.extend(Validations) {
	@attr('string', {
		defaultValue() {
			return 'field-' + uuid();
		}
	}) _id;

	@attr('string', {
		readOnly: true,
		defaultValue(model) {
			/**
			 * Here we are finding the parent model attr key in fragments/alert-integration/payload-mappings.js.
			 * For validation in this model we need it.
			 * For additional_info we need validate field_name.
			 */
			let parentKey = '';
			model.payload_mappings.eachAttribute( attr => {
				const frag = model.payload_mappings[attr];
				let isExist = false;
				if( frag === model) {
					isExist = true;
				} else if(isArray(frag)) { // additional_info && tags
					isExist = !!frag.find(childFrag => childFrag === model);
				}
				isExist && (parentKey = attr);
			});
			return parentKey;
		}
	}) parentKey;

	@attr('string', {
		readOnly() { return this.model.parentKey !== 'additional_info'}
	}) field_name;

	@attr('string') regex;

	@attr('string') source;

	@attr('string') template;

	@fragmentOwner() payload_mappings;

	emailComponents = EMAIL_SOURCE_OPTIONS(this.intl);

	@reads('payload_mappings.integration.emailSamplePayload') emailSamplePayload;

	@service intl;

	get isAdditionalInfo() {
		return this.parentKey === 'additional_info';
	}

	/**
	 * This is suppress the warning. After @each in validation we should not have multiple child attr.
	 * Ex:
	 * *.@each.validations.isValid - Warning
	 * *.@each.isValidationsValid - OK
	 */
	get isValidationsValid() {
		return this.validations.isValid;
	}

	get payloadKey() {
		const source = this.source;
		const component = this.emailComponents.find(comp => comp.id === source);
		return component?.payloadKey;
	}

	get matchGroupCount() {
		return this.regexResult?.length - 1 || 0;
	}

	get regexResult() {
		try {
			const payloadStr = this.emailSamplePayload[this.payloadKey] || '';
			const regexObj = new RegExp(this.regex, 'gm');
			const result = regexObj.exec(payloadStr);
			return result;
		} catch (error) {
			return error;
		}
	}

	get hasRegexError() {
		return this.regexResult instanceof Error;
	}

	get preview() {
		const template = this.template;
		if(!this.hasRegexError && template) {
			const regexMatchGroupOptions = REGEX_MATCH_GROUP_OPTIONS(this.intl, this);
			const option = regexMatchGroupOptions.find(opt => template === opt.id);
			if(this.regexResult?.length && option) {
				return option.isGroup ? this.regexResult.groups?.[option.value] : this.regexResult[option.index];
			}
		}
		return '';
	}

}
