import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { all } from 'ember-concurrency';

export default class ScheduleShowRoute extends Route {

	@service('oncall-schedule') oncallScheduleService;
	@service router;
	@service store;

	async model(params) {
		const [model] = await all([
			this.store.findRecord('schedule', params.schedule_id, {
				reload: true
			}),
			this.oncallScheduleService.libPhoneNumberTaskInstance,
		]);
		return model;
	}

	buildRouteInfoMetadata() {
		return {...this.router.currentRoute?.metadata};
	}

}
