import Route from '@ember/routing/route';

export default class ConfigSetsShowRoute extends Route {

	model(params) {
		return this.store.findRecord('config-set', params.id);
	}
}
