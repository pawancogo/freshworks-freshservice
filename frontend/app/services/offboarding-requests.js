import PcrStorageService from 'freshservice/services/pcr-storage';
import { MODULE_CONFIG } from 'freshservice/constants/employees/offboarding/module-config';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class OffboardingRequestsService extends PcrStorageService {
	@service store;

	@tracked isViewLoading = false;

  constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);
	}

	/* 
		* Overriding these methods in `PcrStorageService`. 
		* We don't store the headers in local storage for Employee journey modules.
		* Instead we make GET /headers. 
	*/
	get tableHeadersKey() {
		return undefined;
	}

	get tableHeaders() {
		return undefined;
	}

	set tableHeaders(headers) {
	}
}