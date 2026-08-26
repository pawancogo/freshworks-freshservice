import PathForProxyAdapter from 'freshservice/Class/PathForProxyAdapter';

export default class ReleaseFilterAdapter extends PathForProxyAdapter {
	urlForFindRecord(id, modelName, snapshot) {
		if (snapshot.adapterOptions?.fetchUnSavedLegacyFilter) {
			return `${this.host}/${modelName}s/${id}?unsaved_filter=true`;
		}
		return super.urlForFindRecord(...arguments);
	}
}
