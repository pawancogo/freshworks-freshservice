import OcsAdapter from './ocs';

export default class IncidentNotificationAdapter extends OcsAdapter {

	namespace = 'oncall';

	//BE is accepting url as incident-notifications instead of singular name, we are changing the url.
	pathForType = () => {
		return "incident-notifications";
	}

	urlForQueryRecord(query, modelName) {
		let url = super.urlForQueryRecord(query, modelName);

		if(query?.wsId) {
			url = `${this.host}/${this.namespace}/ws/${query.wsId}/${this.pathForType()}`;
			delete query['wsId'];
		}

		return url;
	}
}
