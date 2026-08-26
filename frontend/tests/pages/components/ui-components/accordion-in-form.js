import { clickable } from 'ember-cli-page-object';
export default {
  scope: '.accordion-in-form',
	isExpanded: {
		scope: '.ui-accordion-item-expanded'
	},
	header: {
		scope: '.ui-accordion-header-trigger',
		click: clickable(),
		title: {
			scope: '.accordion-in-form-title'
		},
		description: {
			scope: '.accordion-in-form-sub-title'
		}
	}
};
