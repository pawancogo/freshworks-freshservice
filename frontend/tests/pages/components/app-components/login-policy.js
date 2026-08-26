import {
  collection,
	attribute
} from 'ember-cli-page-object';

export const authModes = collection('.auth-mode-pill', {
	type: {
		scope: '.auth-mode-text',
		icon: {
			scope: '.auth-mode-icon',
			name: attribute('data-test-auth-icon')
		}
	},
	icon: {
		scope: '>.auth-mode-icon',
		opted: attribute('data-test-auth-opted')
	}
});

export default {
  scope: '.login-policy-container',
	title: {
		scope: '.auth-modes-title'
	},
	policyType: {
		scope: '[data-test-id="login-policy-type"]'
	},
	editPolicyLink: {
		scope: '[data-test-id="login-policy-edit-link"]',
		url: attribute('href')
	},
	authModes: authModes,
	authModeInfo: {
		scope: '.auth-mode-info'
	},
	orgAdmins: {
		scope: '.org-admin-section',
		button: {
			scope: '.org-admin-button'
		},
		list: collection('.org-admin-list-item', {
			name: {
				scope: '.org-admin-name'
			},
			email: {
				scope: '.org-admin-email-section'
			},
			copy: {
				scope: '.copy-btn',
				clipboardText: attribute('data-clipboard-text')
			}
		})
	}
};
