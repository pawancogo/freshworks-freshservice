import BaseDashboardSerializer from 'freshservice/serializers/dashboard';

export default class MSPDashboardSerializer extends BaseDashboardSerializer {
	serialize() {
		let json = super.serialize(...arguments);

		if (json.visibility?.workspace_id === null) {
			delete json.visibility?.workspace_id;
		}

		return json;
	}
}
