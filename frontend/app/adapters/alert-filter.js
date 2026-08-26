import PathForProxyAdapter from 'freshservice/Class/PathForProxyAdapter';
import { AMS_NAMESPACE } from 'freshservice/constants/ams/common';

export default class AlertFilterAdapter extends PathForProxyAdapter {

	// TODO:ITOM:AMS: <Extend AMSAdminAdapter once all BE supports dasherize api URLs : FS-161372>
	get host() {
	return `${super.host}/${AMS_NAMESPACE}`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		if (snapshot.adapterOptions?.fetchUnSavedLegacyFilter) {
			return `${this.host}/${modelName}s/${id}?unsaved_filter=true`;
		}
		return super.urlForFindRecord(...arguments);
	}
}
