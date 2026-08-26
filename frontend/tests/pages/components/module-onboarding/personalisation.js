import { create } from 'ember-cli-page-object';

const personalisationPage = create({
	scope: '.onboarding-personalisation',
	reviewSupportEmailPill: {
		scope: '[data-test-id="open-support-email-modal"]',
	},
	reviewSupportPortalPill: {
		scope: '[data-test-id="open-support-portal-modal"]'
	}
})

export default personalisationPage;
