import Route from '@ember/routing/route';

export default class IndexRoute extends Route {
  beforeModel(transition) {
		transition.abort();
	  this.transitionTo('dashboard.index');
		return;
  }
}
