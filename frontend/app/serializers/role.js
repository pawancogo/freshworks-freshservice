import ApplicationSerializer from './application';
import { setModelPrivileges } from 'freshservice/utils/roles-utils';

export default class RoleSerializer extends ApplicationSerializer {
	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		
		// derive privileges from form data & set
		setModelPrivileges(json, snapshot.record.handlePlayGod);

		return json;
	}
}
