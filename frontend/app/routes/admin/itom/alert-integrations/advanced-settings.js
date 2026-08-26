import Route from '@ember/routing/route';
export default class AdvancedSettingsRoute extends Route {
	model(params){
		return {
      id: params.integration_id
    };
	}
}