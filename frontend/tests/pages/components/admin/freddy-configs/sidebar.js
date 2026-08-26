import { create, isVisible, clickable } from 'ember-cli-page-object';

export default create({
	scope: '.sidebar-container',
	isVisible: isVisible(),
	
	mainTitle: {
		scope: '.main-title',
		isVisible: isVisible()
	},
	
	copilotBanner: {
		scope: '.copilot-licenses-banner',
		isVisible: isVisible(),
		
		title: {
			scope: '.banner-content',
			isVisible: isVisible()
		},
		
		description: {
			scope: '.banner-desc',
			isVisible: isVisible()
		},
		
		assignButton: {
			scope: '.assign-license-button',
			isVisible: isVisible(),
			click: clickable()
		}
	}
});

