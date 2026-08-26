import { create, isVisible } from 'ember-cli-page-object';

export default create({
	scope: '.firehydrant-widget-section',

	isVisible: isVisible(),

	shimmer: {
		scope: '.shimmer-details-sidebar-widget',
		isVisible: isVisible(),
	},

	marketplaceContainer: {
		scope: '.marketplace-app-container.ticket_sidebar',
		isVisible: isVisible(),
	},
});
