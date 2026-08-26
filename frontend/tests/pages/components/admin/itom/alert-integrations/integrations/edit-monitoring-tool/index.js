import { create, hasClass, collection, text } from 'ember-cli-page-object';
import FieldMapper from '../manage-integrations/payload-mapping/field-mapper';

export default create({
	scope: '.edit-monitoring-tool-container',
	advancedSettingsCta: {
		scope: '[data-test-btn="advance-settings"]'
	},
	headerActions: {
		scope: '.edit-monitoring-tool-header-actions',
		menu: {
			scope: '.btn.btn-icon'
		},
		dropdown: {
			scope: 'ul[role="menu"]',
			delete: {
				scope: '[data-test-id="btn-delete-integration"]'
			}
		}
	},
	editEmailPayloadCta: {
		scope: '[data-test-btn="edit-email-sample"]'
	},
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
	emailPreview: {
		scope: '#mon-tool-payload-text',
		from: {
			scope: '[data-test-content="from"]'
		},
		subject: {
			scope: '[data-test-content="subject"]'
		},
		bodyText: {
			scope: '[data-test-content="body_text"]'
		}
	},
	footer: {
		save: {
			scope: '[data-test-btn="save-integration-details"]',
			isDisabled: hasClass('disabled')
		},
		next: {
			scope: '[data-test-btn="save-integration-details-next"]',
		}
	},
	payloadMapping: collection('.card-row-wrapper', {
		row: FieldMapper
	}),
});
