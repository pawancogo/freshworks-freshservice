import Service from '@ember/service';
import { inject as service } from '@ember/service';

import { getShowPageRoute } from 'freshservice/utils/common';


export default class TcprCommonService extends Service {
	@service router;
	@service currentUser;

	transitionToModuleDetail(id, module, modulePlural) {
		return this.router.transitionTo(getShowPageRoute(modulePlural), id);
	}
}
