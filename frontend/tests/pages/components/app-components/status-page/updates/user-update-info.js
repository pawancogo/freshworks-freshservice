import { attribute } from 'ember-cli-page-object';

const SELECTORS = {
	avatar: '.avatar__icon',
	details: '[data-test-id="status-update-user-info"]'
}

export default {
  avatar: {
		scope: SELECTORS.avatar,
		classNames: attribute('class')
	},
	details: {
		scope: SELECTORS.details
	}
};
