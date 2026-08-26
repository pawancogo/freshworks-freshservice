import {
	property,
	collection,
	create
} from "ember-cli-page-object";

import AccordionInForm from 'freshservice/tests/pages/components/ui-components/accordion-in-form';
import inputField from 'freshservice/tests/pages/components/ui-components/form-field';

const accordion = { ...AccordionInForm };
delete accordion.scope;

export default create({
	scope: '[data-test-field-name="status-page-advanced-form"]',
	accordions: collection('.render-component .accordion-in-form', accordion),
	topStatusMessage: {
		scope: '[data-test-field-name="settings.top_status_message"]',
		...inputField
	},
	seoSwitch: {
		scope: '.switch-with-description-wrapper',
		input: {
			scope: '.switch-with-description-switch input',
			checked: property('checked')
		},
		title: {
			scope: '.switch-with-description-title'
		},
		description: {
			scope: '[data-test-id="allow-search-engine-description"]'
		},
		note: {
			scope: '[data-test-id="allow-search-engine-note"]'
		}
	},
	metaTitle: {
		scope: '[data-test-field-name="settings.seo_meta.title"]',
		...inputField
	},
	metaKeywords: {
		scope: '[data-test-field-name="settings.seo_meta.keywords"]',
		...inputField
	},
	metaDescription: {
		scope: '[data-test-field-name="settings.seo_meta.description"]',
		...inputField
	},
	googleAnalytics: {
		scope: '[data-test-field-name="settings.google_analytics_tracking_id"]',
		...inputField
	}
});
