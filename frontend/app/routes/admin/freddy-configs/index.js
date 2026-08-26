import Route from "@ember/routing/route";

export default class FreddyConfigsRoute extends Route{

	beforeModel(transition) {
		transition.abort();
		this.transitionTo('admin.freddy-features');
	}

}
