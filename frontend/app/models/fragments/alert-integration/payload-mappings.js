import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import DS from 'ember-data';
import { alias } from 'macro-decorators';
import { buildValidations, validator } from 'ember-cp-validations';
import { fragmentArray, fragment, fragmentOwner } from 'ember-data-model-fragments/attributes';

import Fragment from 'ember-data-model-fragments/fragment';
const { attr } = DS;

const Validations = buildValidations({
	severity: validator('inline', {
		validate(value, options, model) {
			return model.severity.validations.isValid || this.model.intl.t('fs.validation.required');
		},
		dependentKeys: ['model.severity.validations.isValid']
	}),
});

export default class PayloadMapping extends Fragment.extend(Validations) {
	@service intl;

	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) node;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) resource;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) metric_name;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) metric_value;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) message;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) description;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) severity;
	@fragment('fragments/alert-integration/webhook-payload-map', {
		defaultValue() {
			return {}
		}
	}) occurrence_time;
	@fragmentArray('fragments/alert-integration/webhook-payload-map', {
		typeKey: 'tags',
		defaultValue() {
			return A([]);
		}
	}) tags;
	@fragmentArray('fragments/alert-integration/webhook-payload-map', {
		typeKey: 'additionalInfo',
		defaultValue() {
			return A([]);
		}
	}) additional_info;
	@alias('metric_name') metricName;
	@alias('metric_value') metricValue;
	@alias('additional_info') additionalInfo;
	@alias('occurrence_time') occurrenceTime;
	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) mandatoryFields;
	@attr('raw', {
		defaultValue() {
			return {
				regex: {},
				values: {}
			}
		}
	}) emailErrorMap;
	@fragmentOwner() integration;
}
