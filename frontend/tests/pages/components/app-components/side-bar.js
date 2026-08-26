import {
  collection,
	attribute
} from 'ember-cli-page-object';

export default {
  scope: '.fs-side-bar-wrapper',
	sidebarSections: collection('[data-test-id="side-bar-section"]', {
		header: {
			scope: '.side-bar-header'
		},
		descriptions: collection('.side-bar-description'),
		link: {
			scope: '.side-bar-link',
			url: attribute('href'),
			icon: {
				scope: '.side-bar-link-icon'
			}
		}
	})
};
