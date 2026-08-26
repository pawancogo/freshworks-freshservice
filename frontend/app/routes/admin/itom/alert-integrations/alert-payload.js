import Route from '@ember/routing/route';
export default class EditPayloadRoute extends Route {
	model(params){
		return {
			id:params.integration_id
		};
	}
}