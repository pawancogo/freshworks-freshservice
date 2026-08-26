import WsIndexRoute from 'freshservice/routes/admin/workspaces/migrate/index';

export default class ConfigSetsReviewRoute extends WsIndexRoute {

	model(params) {
		return this.store.findRecord('config-set', params.id);
	}
}
