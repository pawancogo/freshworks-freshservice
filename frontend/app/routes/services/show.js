import Route from '@ember/routing/route';
export default class ItomServicesShowRoute extends Route {
	model(params){
		return {
      id: params.service_id
    };
	}
}
