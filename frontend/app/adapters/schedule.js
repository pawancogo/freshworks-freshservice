import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import OcsAdapter from './ocs';

export default class ScheduleAdapter extends OcsAdapter {

	@service('alerts') alertsService;

	namespace = `oncall/${workspaceUrlPrefix(true)}`;

	pathForType = () => {
		return "schedules";
	}

	handleResponse(status, headers, payload, requestData) {
		this.alertsService.isOcsTrialAccount = ("x-ocs-trial-limit-exceeded" in headers);
		return super.handleResponse(status, headers, payload, requestData);
	}

	urlForCreateRecord(modelName, snapshot) {
		let url = `${this.host}/${this.namespace}/schedules`;
		let workspaceName = snapshot.adapterOptions['workspace_name'];
		if(!!workspaceName){
			return `${url}?workspace_name=${encodeURIComponent(workspaceName)}`;
		}
		return url;
	}

	ajaxOptions(url, type, options) {
		let hash = super.ajaxOptions(url, type, options);
		if (type !== 'GET') {
			hash.headers = { ...hash.headers, ...this.headers };
		}
		return hash;
	}
}
