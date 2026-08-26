import Route from '@ember/routing/route';

export default class StatusPagesShowCustomization extends Route {
	// Redirect to page-information as the default customization tab
	beforeModel(transition) {
		transition.abort();
		this.transitionTo('admin.status-pages.show.customization.page-information');
	}
}
