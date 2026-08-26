
import DS from 'ember-data';
import Fragment from 'ember-data-model-fragments/fragment';
import { fragmentArray, fragment, fragmentOwner } from 'ember-data-model-fragments/attributes';
import { alias } from 'macro-decorators';
import { buildValidations, validator } from 'ember-cp-validations';


const { attr } = DS;

const Validations = buildValidations({
	node: validator('inline', {
		validate(value, options, model) {
			return model.node.validations.isValid;
		},
		dependentKeys: ['model.node.validations.isValid']
	}),
	resource: validator('inline', {
		validate(value, options, model) {
			return model.resource.validations.isValid;
		},
		dependentKeys: ['model.resource.validations.isValid']
	}),
	metric_name: validator('inline', {
		validate(value, options, model) {
			return model.metric_name.validations.isValid;
		},
		dependentKeys: ['model.metric_name.validations.isValid']
	}),
	metric_value: validator('inline', {
		validate(value, options, model) {
			return model.metric_value.validations.isValid;
		},
		dependentKeys: ['model.metric_value.validations.isValid']
	}),
	message: validator('inline', {
		validate(value, options, model) {
			return model.message.validations.isValid;
		},
		dependentKeys: ['model.message.validations.isValid']
	}),
	severity: validator('inline', {
		validate(value, options, model) {
			return model.severity.validations.isValid;
		},
		dependentKeys: ['model.severity.validations.isValid']
	}),
	additional_info: validator('has-many', {
		validate(value, options, model) {
			return model.additional_info.every(payload => payload.validations.isValid);
		},
		dependentKeys: ['model.additional_info.@each.isValidationsValid']
	}),
	tags: validator('has-many', {
		validate(value, options, model) {
			return model.tags.every(payload => payload.validations.isValid);
		},
		dependentKeys: ['model.tags.@each.isValidationsValid']
	})
});

export default class IntegrationPayloadMappingFragment extends Fragment.extend(Validations) {

	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) node;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) resource;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) metric_name;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) metric_value;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) message;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) description;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) severity;
	@fragment('fragments/alert-integration/payload-map', {
		defaultValue() {
			return {}
		}
	}) occurrence_time;

	@fragmentArray('fragments/alert-integration/payload-map', {
		defaultValue() {
			return []
		}
	}) tags;

	@fragmentArray('fragments/alert-integration/payload-map', {
		typeKey: 'additionalInfo',
		defaultValue() {
			return []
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
