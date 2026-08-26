import { property } from 'ember-cli-page-object';

export default {
  scope: '.switch-with-description-wrapper',
	input: {
		scope: '.switch-with-description-switch input',
		checked: property('checked')
	},
	title: {
		scope: '.switch-with-description-title'
	},
	description: {
		scope: '.switch-with-description-content-sub-title'
	}
};
