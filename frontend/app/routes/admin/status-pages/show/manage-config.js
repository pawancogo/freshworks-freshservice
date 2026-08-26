import Route from '@ember/routing/route';

export default class StatusPagesShowManageConfigRoute extends Route {
	// This route inherits the status page model from its parent route
	// No additional model loading needed since parent already loads the status page

	model() {
		// Return the parent model (status page)
		return this.modelFor('admin.status-pages.show');
	}
}
