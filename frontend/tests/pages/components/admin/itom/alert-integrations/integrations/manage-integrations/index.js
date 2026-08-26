import { create, hasClass, collection, text } from 'ember-cli-page-object';
import FieldMapper from './payload-mapping/field-mapper';

export default create({
	scope: '.alerts_admin_itom_alert_integration_show',
	emailToggle: {
		scope: '[data-test-id="toggle-email-sample-mapping"] input[type="checkbox"]'
	},
	name: {
		scope: '.integration-name input'
	},
	from: {
		scope: '.email-sample-from input'
	},
	subject: {
		scope: '.email-sample-subject input'
	},
	textarea: {
		scope: 'textarea[propertyname="bodyText"]'
	},
	customPayloadMapping: {
		scope: '.custom-payload-mapping',
		reactComponent: {
			scope: '#react-alert-payload-mapping'
		},
		shimmer: {
			scope: '.custom-payload-mapping-shimmer-container'
		}
	},
	alertAggregation: {
		scope: '[data-field-key="alertAggregationFields"]',
		error: text('.field-error')
	},
	payloadPreview: {
		scope: '.webhook-payload-preview-container',
		editPayload: {
			scope: '[data-test-id="webhook-edit-payload-button"]'
		},
		preview: {
			scope: '.webhook-payload-preview-content pre'
		}
	},
	footer: {
		save: {
			scope: '[data-test-btn="save-integration-details"]',
			isDisabled: hasClass('disabled')
		},
		next: {
			scope: '.sticky-footer > button.btn-primary'
		}
	},
	payloadMapping: collection('.card-row-wrapper', {
		row: FieldMapper
	}),
});
