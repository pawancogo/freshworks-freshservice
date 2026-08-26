import {
	attribute,
	collection,
  create,
	property
} from 'ember-cli-page-object';
import customRadioGroup from 'freshservice/tests/pages/components/ui-components/custom-radio-group';
import loginPolicy, { authModes } from 'freshservice/tests/pages/components/app-components/login-policy';
import ipRanges from 'freshservice/tests/pages/components/app-components/ip-ranges';
import emailDomainsPage from 'freshservice/tests/pages/components/admin/status-page/security-settings/email-domains';

const modalObject = {
	header: {
		scope: '.ember-modal-header'
	},
	description: {
		scope: '.ember-modal-body'
	},
	footer: {
		scope: '.ember-modal-footer',
		cancel: {
			scope: '[data-test-id="modal-cancel"]'
		},
		submit: {
			scope: '[data-test-id="modal-submit"]'
		}
	}
};

export default create({
	scope: '.status-pg-security-settings-main',
	header: {
		scope: '.status-pg-security-settings-header',
		title: {
			scope: '[data-test-id="title"]'
		},
		description: {
			scope: '[data-test-id="sub-title"]'
		}
	},
	form: {
		scope: '.ember-form [data-test-field-name="status-page-security-settings-form"]',
		statusPageType: {
			...customRadioGroup,
			statusPageOptionLabel: {
				scope: '.radio-field',
				labels: collection('.form-field--label', {
					icon: {
						scope: '.status-page-type-option-icon',
						name: attribute('data-test-icon')
					},
					title: {
						scope: '.status-page-type-option-title'
					},
					description: {
						scope: '.status-page-type-option-description'
					}
				})
			}
		},
		emailDomains: emailDomainsPage,
		loginPolicy: {
			scope: '[data-test-id="ss-login-policy"]',
			title: {
				scope: '[data-test-id="ss-login-policy-title"]'
			},
			description: {
				scope: '[data-test-id="ss-login-policy-sub-title"]'
			},
			subscriberLoginPolicy: {
				...loginPolicy
			},
			// Inner block only; outer .external-login-policy-container is always in DOM when ASM is on
			externalUserLoginPolicy: {
				scope: '.external-login-policy-container .login-policy-auth-modes',
				title: {
					scope: '.auth-modes-title'
				},
				authModes,
				info: {
					scope: '.auth-mode-info'
				}
			}
		},
		ipRestrictions: {
			scope: '.ss-ip-restrictions-section',
			title: {
				scope: '[data-test-id="ss-ip-restrictions-title"]',
			},
			ipRestrictionsSwitch: {
				scope: '.ss-ip-restrictions-switch input',
				enabled: property('checked')
			},
			ipRestrictionsDetails: {
				scope: '.ss-ip-restriction-details',
				title: {
					scope: '.ss-section-header'
				},
				description: {
					scope: '.ss-section-sub-title'
				}
			},
			ipRanges
		}
	},
	footer: {
		scope: '.status-page-security-settings-footer',
		submit: {
			scope: '.form-button--submit',
			disabled: property('disabled')
		},
		cancel: {
			scope: '.form-button--reset'
		}
	},
	sidebar: {
		scope: '.fs-side-bar-wrapper',
		sections: collection('[data-test-id="side-bar-section"]', {
			header: {
				scope: '.side-bar-header'
			},
			contentList: collection('.side-bar-description'),
			link: {
				scope: '.side-bar-link',
				url: attribute('href'),
				icon: {
					scope: '.side-bar-link-icon'
				}
			}
		})
	}
});

export const statusPageTypeConfirmModals = create({
	scope: '.status-page-type-confirm-modal',
	...modalObject
});

export const restrictConfirmModal = create({
	scope: '.restrict-confirmation-modal',
	...modalObject
});

export const cancelConfirmModal = create({
	scope: '.cancel-confirmation-modal',
	...modalObject
});
