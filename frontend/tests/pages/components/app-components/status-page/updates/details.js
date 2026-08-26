import { hasClass, isPresent, text, attribute, collection } from 'ember-cli-page-object';
import UserUpdateInfo from 'freshservice/tests/pages/components/app-components/status-page/updates/user-update-info';
import NotifySubscribersToggle from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

export default {
	container: {
		scope: '.status-update-container',
		isPrivateMode: hasClass('private_mode'),
		isSilentMode: hasClass('silent_mode'),
	},

	privateBadge: {
		scope: '.ember-badge-success[data-test-id="status-private-update-badge"]',
		isPresent: isPresent(),
		text: text(),
		lockIcon: {
			scope: 'svg',
			isPresent: isPresent(),
			ariaHidden: attribute('aria-hidden'),
			focusable: attribute('focusable'),
		},
	},

	silentBadge: {
		scope: '.ember-badge-grey[data-test-id="status-silent-update-badge"]',
		isPresent: isPresent(),
		text: text(),
	},

	notifySubscribersToggle: NotifySubscribersToggle,

	updatedBy: UserUpdateInfo,
	message: {
		scope: '[data-test-id="view-more-section"] .view-more-body',
		text: text(),
	},

	viewMoreSection: {
		scope: '[data-test-id="view-more-section"]',
		injectedImages: collection('img[src="x"]', {
			isPresent: isPresent(),
		}),
	},
	actionsDropdown: {
		scope: '[data-test-id="status-update-actions-dd"]',
		isPresent: isPresent(),
		trigger: {
			scope: '[data-test-id="status-update-actions-dd-trigger"]',
		},
		edit: {
			scope: '[data-test-id="edit-btn"]',
			isPresent: isPresent(),
		},
		delete: {
			scope: '[data-test-id="delete-btn"]',
			isPresent: isPresent(),
		},
	},
};
