import Route from '@ember/routing/route';

export default class SlackSettingsRoute extends Route {
	/** Backend sends ?setup=true post install, we update the this.setup with the same */
	queryParams = {
		setup: { replace: true },
		workspace_id: { replace: true }
	};

	model() {
		return this.modelFor('admin.slack');
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.set('model', model);
	}
}
