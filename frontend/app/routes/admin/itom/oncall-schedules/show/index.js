import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { all } from 'ember-concurrency';

export default class ScheduleShowIndexRoute extends Route {

	@service('oncall-schedule') oncallScheduleService;
	@service router;
	@service store;

	metaFromPreviousRoute = null;

	beforeModel(transition) {
		this.metaFromPreviousRoute = transition.from?.metadata;
	}

	async model() {
		const [model] = await all([
			this.modelFor('admin.itom.oncall-schedules.show'),
			this.oncallScheduleService.libPhoneNumberTaskInstance,
		]);
		return model;
	}

	buildRouteInfoMetadata() {
		return {...this.metaFromPreviousRoute};
	}
}
