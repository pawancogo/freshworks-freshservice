import { A } from '@ember/array';
import DS from 'ember-data';
import { inject as service } from '@ember/service';
import { fragment } from 'ember-data-model-fragments/attributes';
import Copyable from 'ember-data-copyable';
import { memberAction } from 'ember-api-actions';
import { buildValidations, validator } from 'ember-cp-validations';
import { belongsTo } from 'ember-data/relationships';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { FIELD_MAPPING_VALIDATIONS, PAYLOAD_CONFIG_STATUS } from 'freshservice/constants/ams/integration';

const { Model, attr } = DS;

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', { min: 1, max: 255 }),
		],
	},
	payloadMappingsNew: validator('inline', {
		dependentKeys: ['model.payloadMappingsNew.validations.isValid'],
		validate(value, options, model) {
			// If feature flag is enabled, skip validation
			if (model.isPayloadValidationDisabled) {
				return true;
			}

			// Otherwise, use the nested validation result
			return model.payloadMappingsNew.validations.isValid;
		}
	}),
	severityMappings: validator('inline', {
		validate(value, options, model) {
			// If feature flag is enabled, skip validation
			if (model.isPayloadValidationDisabled) {
				return true;
			}

			// Otherwise, use the nested validation result
			return model.severityMappings.validations.isValid;
		},
		dependentKeys: ['model.severityMappings.validations.isValid']
	}),
	description: validator('length', { min: 0, max: 1000 }),
	alertAggregationFields: [
		validator('inline', {
			validate(value, options, model) {
				// Check if we should validate at all
				const shouldValidate = !model.isPayloadValidationDisabled && (model.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.SAVED);

				// If we shouldn't validate, return true immediately
				if (!shouldValidate) return true;

				// Otherwise, perform the actual validation
				const length = value?.length ?? 0;

				const { MIN, MAX } = FIELD_MAPPING_VALIDATIONS.ALERT_AGGREGATION_FIELDS;
				if (length === 0) {
					return model.intl.t('fs.validation.value_required');
				}
				if (length < MIN || length > MAX) {
					return model.intl.t('fs.ams.admin.mtool.aggregation.hint');
				}
				return true;
			},
			dependentKeys: ['model.currentAccount.tempFeatures.[]', 'model.payloadConfigurationState']
		}),
	],
});

export default class AlertIntegrationModel extends Model.extend(Copyable, Validations) {
	@service currentAccount;
	@service intl;

	/**
	 * @description: Associated Source Id
	 * @type: Number
	 */
	@attr('number') sourceId;


	/**
	 * @description: Associated alerts if present
	 * @type: Boolean
	 */
	@attr('boolean') alerts;

	/**
		* @description: Alert aggregation fields
		* @type: Object
		*/
	@attr('raw', {
		defaultValue() {
			return A([]);
		}
	}) alertAggregationFields;

	/**
		* @description: Associated Assets/Services if present
		* @type: Object
		*/
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) assetMappingSettings;

	/**
	 * @description: Generated auth key for the integration
	 * @type: String
	 */
	@attr('string') authKey;

	/**
	 * @description: Name of the integration
	 * @type: String
	 * @min-length: 1
	 * @max-length: 255
	 */
	@attr('string') name;

	/**
	 * @description: Description about the Integration
	 * @type: String
	 * @min-length: 0
	 * @max-length: 1000
	 */
	@attr('string') description;

	/**
 * @description: Contains the fields having disabled values
 * @type: Object
 */
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) mandatoryFields;

	/**
	 * @description: Hash of payload labels parsed from payload
	 * @type: Object
	 */
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) payloadLabels;

	/**
	 * @description: Payload data about the Integration (default/custom)
	 * @type: Object
	 */
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) payload;

	/**
	 * @description: Pending payload data from monitoring tool that is yet to be confirmed (step 2)
	 * @type: Object
	 */
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) pendingPayload;

	/**
	 * @description: Hash of Sample Email Payload
	 * @type: Object
	 */
	@fragment('fragments/alert-integration/email-sample-payload', {
		defaultValue() {
			return {};
		}
	}) emailSamplePayload;

	/**
	 * @description: Hash of Unsaved Sample Email Payload
	 * @type: Object
	 */
	@fragment('fragments/alert-integration/email-sample-payload', {
		defaultValue() {
			return {};
		}
	}) unsavedEmailPayload;

	/**
	 * @description: Hash of Alert Field mappings
	 * @type: Object
	 */
	@fragment('fragments/alert-integration/payload-mappings-new', {
		defaultValue() {
			return {};
		}
	}) payloadMappingsNew;

	@fragment('fragments/alert-integration/payload-mappings', {
		defaultValue() {
			return {};
		}
	}) payloadMappings;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) customPayloadMappings;

	/**
	 * @description: Hash of Alert severity mappings
	 * @type: Object
	 */
	@fragment('fragments/alert-integration/severity-mappings', {
		defaultValue() {
			return {};
		}
	}) severityMappings;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) settings;

	/**
	 * @description: State of the integration
	 * @type: Number
	 * @values: 1 - draft, 2 - enabled, 3 - disabled
	 */
	@attr('number') state;

	/**
	 * @description: Current Step of the integration
	 * @type: Number
	 * @values: 1 - Configuration, 2 - Field Mapping
	 */
	@attr('number') step;

	/**
	 * @description: Created date of the Integration
	 * @type: Date
	 * @format: ISO
	 */
	@attr('date', { readOnly: true }) createdAt;

	/**
	 * @description: Last updated date of the integration
	 * @type: Date
	 * @format: ISO
	 */
	@attr('date', { readOnly: true }) updatedAt;

	/**
	 * @description: Email for the integration
	 * @type: String
	 * @min-length: 1
	 * @max-length: 255
	 */
	@attr('string') email;

	/**
	 * @description Additional settings like Alert Group/Reopen Intervals/Aggregation Interval
	 * @type: Object
	 */
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) advanced_settings;

	@attr('string') webhookSamplePayload;

	/**
	 * @description: Running State of the integration
	 * @type: String
	 **/
	@attr('string') runningState;

	@attr('number') workspaceId;
	@belongsTo('service') service;

	/**
	 * @description: Associated Source
	 * @type: Source Object
	 */
	@belongsTo('source') source;

	/**
	 * @description: Auto payload config status
	 * @type: String
	 */
	@attr('number') payloadConfigurationState;


	get supportLink() {
		return SUPPORT_ARTICLE_LINKS.INTEGRATION_STEP4[this.source.get('icon')]
	}

	get isPayloadMappingsAvailable() {

		const isAdditionalInfoExist = this.payloadMappingsNew.additionalInfo.find(rule => rule?.source);
		const isTagsExist = this.payloadMappingsNew.tags.find(rule => rule?.source);
		const keys = ['node', 'resource', 'metric_name', 'metric_value',
			'message', 'description', 'severity', 'occurrence_time'];
		const isOtherKeyExist = keys.some(key => this.payloadMappingsNew[key]?.source);
		return isAdditionalInfoExist || isTagsExist || isOtherKeyExist;
	}

	get isPayloadValidationDisabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	/**
	 * @type: GET
	 * @url: '/integrations/:id/services'
	 * @description: Fetches services for the given integration based on id
	 */
	fetchServices = memberAction({
		path: 'services',
		type: 'get',
		urlType: 'findRecord',
	})

	/**
	 * @type: PUT
	 * @url: /integrations/:id',
	 * @description: updates the payload config status
	 */
	updatePayloadConfigurationState = memberAction({
		path: '',
		type: 'put',
		before(payload = {}) {
			return {
				source_id: this.sourceId,
				...payload
			}
		},
		after(response) {
			this.store.pushPayload({
				integration: {
					id: response.integration.id,
					payload_configuration_state: response?.integration.payload_configuration_state,
				}
			});
			return response;
		}
	})

	/**
	 * @type: GET
	 * @url: '/integrations/:id'
	 * @description: fetches the payload configuration state and pending payload for the given integration based on id
	 */
	fetchPayloadConfigState = memberAction({
		path: '',
		type: 'get',
		urlType: 'findRecord',
		after(response) {
			this.store.pushPayload({
				integration: {
					id: response.integration.id,
					payload_configuration_state: response?.integration.payload_configuration_state,
					pending_payload: response?.integration?.pending_payload || {},
				}
			});
			return response;
		}
	})

	/**
	 * @type: PUT
	 * @url: '/integrations/:id'
	 * @description: updates the email sample payload alone instead of everything(unsaved changes)
	 */
	updateEmailSample = memberAction({
		path: '',
		type: 'put',
		urlType: 'updateRecord',
		before(emailSample) {
			return { payload: emailSample.serialize() };
		},
		after(response) {
			const { integration } = response;

			// pushing this payload to the store to avoid dirty attributes
			this.store.pushPayload({
				integration: {
					id: integration.id,
					email_sample_payload: integration.payload
				}
			});

			// Rollback the model if only emailSamplePayload is changed
			const changedAttributes = Object.keys(this.changedAttributes());
			if (changedAttributes.length === 1 && changedAttributes.includes('emailSamplePayload')) {
				this.rollbackAttributes();
			}

			return response;
		}
	})
}
