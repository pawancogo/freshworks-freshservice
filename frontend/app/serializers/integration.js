import ApplicationSerializer from './application';
import { inject as service } from '@ember/service';
import {isArray} from '@ember/array';
import { PAYLOAD_CONFIG_STATUS, INTEGRATION_STATES } from 'freshservice/constants/ams/integration';
import { convertPayloadLabelKeys, transformPayloadMappingVersionToOld } from 'freshservice/utils/ams-utils';
import { uuid } from 'freshservice/helpers/uuid';

export default class AlertIntegrationSerializer extends ApplicationSerializer {

	@service currentAccount;

	normalize(store, fieldHash) {
		// {} assigment for integrations list page enable/disable, no severity mappings present
		fieldHash.severity_mappings = fieldHash.severity_mappings || {};
		fieldHash.severity_mappings.mandatoryFields = fieldHash.mandatory_fields?.severity_mappings;
		fieldHash.payload_mappings = fieldHash.payload_mappings || {};
		if (this.currentAccount.hasTempFeature('itom_alert_custom_fields')) {
			fieldHash.custom_payload_mappings = { ...fieldHash.payload_mappings };
			if (fieldHash.payload_labels && fieldHash.email && fieldHash.payload_configuration_state === PAYLOAD_CONFIG_STATUS.SAVED) {
				fieldHash.payload_labels = convertPayloadLabelKeys(fieldHash.payload_labels);
			}
		}
		if (fieldHash?.settings?.payload_mappings_version === 2 && fieldHash.payload_mappings) {
			fieldHash.payload_mappings = transformPayloadMappingVersionToOld(fieldHash.payload_mappings);
		}
		fieldHash.payload_mappings.mandatoryFields = fieldHash.mandatory_fields?.payload;
		if (fieldHash.email) {
			fieldHash.payload_mappings_new = fieldHash.payload_mappings || {};
			fieldHash.payload_mappings = {};
		}
		// TODO: Remove this when merging auto payload edit PR https://github.com/freshdesk/itildesk/pull/34387
		if (fieldHash.step === 1 
				&& fieldHash.payload_configuration_state === PAYLOAD_CONFIG_STATUS.RECEIVED
				&& fieldHash?.pending_payload && Object.keys(fieldHash.pending_payload).length > 0) {
			fieldHash.payload = fieldHash.pending_payload;
		}
		// Converting the hash payload mapping structure with source as key name to string type for all types
		// of integrations except email integration for processing.
		// TODO: We need to handle this when major changes comes in for processing the integrations.
		const payloadMappings = fieldHash.email ? fieldHash.payload_mappings_new : fieldHash.payload_mappings;

		if(!fieldHash.email) {
			Object.keys(payloadMappings).forEach(hash => {
				if (hash !== 'mandatoryFields') {
					if (isArray(payloadMappings[hash])) {
						payloadMappings[hash] = payloadMappings[hash].map(value => ({ _id: value._id, source: value.source }))
					} else {
						payloadMappings[hash] = { _id: payloadMappings[hash]._id, source: payloadMappings[hash]?.source };
					}
				}
			});
		} else {
			/** For Email Integration, We need to map `payload` to `email_sample_payload` and
			 * ember will take care of mapping it to corresponding fields.
			 */
			fieldHash.email_sample_payload = fieldHash.payload;
			fieldHash.payload = {};
			if (!this.currentAccount.hasTempFeature('itom_alert_custom_fields')) {
				Object.keys(payloadMappings).forEach(hash => {
					if(hash != 'mandatoryFields' && hash != 'emailErrorMap') {
						if(!(payloadMappings[hash] || payloadMappings[hash].source)) {
							payloadMappings[hash] = null;
						}
					}
				});
			}
		}
		return super.normalize(...arguments);
	}
	serialize(snapshots) {
		let json = super.serialize(...arguments);
		const isVersion2 = snapshots.record.settings?.payload_mappings_version === 2;

		if(snapshots.record.payloadMappingsNew.hasDirtyAttributes) {
			const payloadMappingsAttr = snapshots.record.payloadMappingsNew.serialize();
			if(Object.keys(payloadMappingsAttr).length > 0) {
				json.payload_mappings = payloadMappingsAttr;
			}
			delete json.payload_mappings_new;
		}
		if(snapshots.record.severityMappings.hasDirtyAttributes) {
			const severityMappingsAttr = snapshots.record.severityMappings.serialize();
			if(Object.keys(severityMappingsAttr).length > 0) {
				json.severity_mappings = severityMappingsAttr;
			}
		}

		// Remove the mandatoryFields for integration model
		if (json.mandatory_fields) {
			json.mandatoryFields = undefined;
		}

		// Remove the mandatoryFields for payload mapping fragment
		if (json.payload_mappings && json.payload_mappings.mandatoryFields) {
			json.payload_mappings.mandatoryFields = undefined;
		}

		// Remove the mandatoryFields for severity mapping fragment
		if (json.severity_mappings && json.severity_mappings.mandatoryFields) {
			json.severity_mappings.mandatoryFields = undefined;
		}

		// Remove email error mapping for email fields
		if (json.payload_mappings && json.payload_mappings.emailErrorMap) {
			json.payload_mappings.emailErrorMap = undefined;
		}

		if (json.payload_configuration_state === PAYLOAD_CONFIG_STATUS.SAVING) {
			json.payload_configuration_state = PAYLOAD_CONFIG_STATUS.SAVED;
		}

		const transientProperties = [
			'payload_labels',
			'webhook_sample_payload',
			'unsaved_email_payload'
		];

		transientProperties.forEach((prop) => {
			if (json?.[prop]) {
				delete json[prop];
			}
		});

		if(snapshots.adapterOptions?.isEmail && json.email_sample_payload) {
			// if payload is empty or null or undefined for each property in email_sample_payload, then delete that property.
			const payloadKeys = Object.keys(json.email_sample_payload);
			const isEmptyPayload = payloadKeys.every((key) => !json.email_sample_payload[key]);
			if (isEmptyPayload) {
				json.email_sample_payload = {};
			}
			json.payload = json.email_sample_payload;
			delete json.email_sample_payload;
		}

		if (snapshots.adapterOptions?.isEligibleForMapping) {
			json.step = 2;
		}

		// Converting back from string type to hash structure for all integrations other than email.
		// Removing the additional_info, tags, occurence_time, severity from payload mapping for email integration.
		const payloadMappings = json.payload_mappings;
		const nonEmailMappingFields = ['mandatoryFields', 'emailErrorMap', 'occurrence_time', 'description'];
		if(payloadMappings) {
			if(snapshots.adapterOptions?.isEmail) {
				payloadMappings['occurrence_time'] = undefined;
				payloadMappings['description'] = undefined;
				Object.keys(payloadMappings).forEach(hash => {
					if(!nonEmailMappingFields.includes(hash)) {
						if(!payloadMappings[hash]) {
							payloadMappings[hash] = {
								...isVersion2 ? { _id: 'field-' + uuid() } : {},
								source: null
							};
						}
					}
				});
			}
		}

		if (json.payload_labels) {
			delete json.payload_labels;
		}

		if (snapshots.adapterOptions?.isAdvancedSettingsSave) {
			return {
				advanced_settings: json.advanced_settings
			}
		}

		if (this.currentAccount.hasTempFeature('itom_alert_custom_fields') && json.custom_payload_mappings) {
			json.payload_mappings = json.custom_payload_mappings;
			delete json.custom_payload_mappings;
		}

		if (snapshots.adapterOptions?.deactivateIntegration) {
			json.payload_mappings = {};
			json.state = INTEGRATION_STATES.DRAFT;
		}

		return json;
	}
}
