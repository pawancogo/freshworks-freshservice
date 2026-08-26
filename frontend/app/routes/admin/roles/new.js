import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { ROLE_TYPE_TEXT_ID_MAP, DEFAULT_TYPE } from 'freshservice/constants/admin/roles/common';

export default class NewRoleRoute extends Route {
	@service currentAccount

	queryParams = {
		type: { refreshModel: true }
	};

	model(params) {
		params['roleType'] = ROLE_TYPE_TEXT_ID_MAP[params.type] || DEFAULT_TYPE;
		delete params.type;
		return this.store.createRecord('role', params);
	}
}
