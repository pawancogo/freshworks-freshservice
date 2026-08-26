import { create, hasClass, text, collection } from 'ember-cli-page-object';

const commonElements = {
	alertBanner: {
		scope: '[data-test-id="fs-alert-id"]',
		isInfoBanner: hasClass('alert-info'),
		isErrorBanner: hasClass('alert-error'),
		content: text('.content')
	},
	selectAuthType: {
		scope: '.ember-power-select-trigger',
	},
	authorization: {
		scope: '.auth-details',
		content: text('.form-field-copy-content'),
		label: text('.form-field-copy-label')
	},
	authCopyBtns: collection('.form-field-copy-wrapper')
}

export default create({
	scope: '.mtool-authorization',
	...commonElements,
	listPage: {
		scope: '.mtool-list-page',
		authDetailsLearnHowFooterLink: {
			scope: '.support-link'
		}
	},
	detailsPage: {
		scope: '.mtool-details-page',
		authDetailsHeading: {
			scope: '.fs-panel-heading',
			authDetailsTitle: {
				scope: '[data-test-title="auth-details"]',
			},
			authDetailsLearnHowHeaderLink: {
				scope: '.support-link'
			}
		}
	}
})
