import ApplicationAdapter from './application';

export default class ServiceAdapter extends ApplicationAdapter {
  buildURL (modelName, id, snapshot, requestType) {
    /**
     * Request url for activities : '/assets/:asset_display_id/activities'.
     *
     * The "fetchActivities" (memberAction) in the service model, make use of this buildURL function
     * under-the-hood to construct the request URL and make api call. (used in ModuleAms::Services::Details::Activities component)
     */

    if(requestType == 'fetchActivities') {
      return `${this.host}/assets/${id}`;
    }

    return super.buildURL(...arguments);
  }

	urlForQuery(query) {
		if(query.reqType === 'associations') {
			let module_name = query.module_name;
			delete query.reqType;
			delete query.module_name;

			return `${this.host}/${module_name}/services`;
		}
		return super.urlForQuery(...arguments);
	}
}
