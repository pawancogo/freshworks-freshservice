import { inject as service } from '@ember/service';
import ScheduleMaintenance from './schedule-maintenance';

export default class ChangeLegacy extends ScheduleMaintenance {
  @service store;

	queryParams = {
		changeId: { refreshModel: true },
	};


	model(params) {
		if(params.changeId) {
			return this.store.findRecord('change', params.changeId, { include: 'stats' });
		}
	}

}

