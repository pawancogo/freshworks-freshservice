import PcrStorageService from 'freshservice/services/pcr-storage';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class JourneyRequestActivitiesService extends PcrStorageService {
	@service store;
	
	@tracked isViewLoading = false;

	constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);
	}
}