import Route from '@ember/routing/route';

export default class StatusPagesShowIndexRoute extends Route {
	// This is the index route for show, no model needed here
	// The parent route (show.js) loads the status page model
	model() {
		return this.modelFor('admin.status-pages.show');
	}
}
