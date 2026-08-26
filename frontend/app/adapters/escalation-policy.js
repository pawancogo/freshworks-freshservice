import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import OcsAdapter from './ocs';

export default class EscalationPolicyAdapter extends OcsAdapter {

	@service('alerts') alertsService;
	@service('oncall-schedule') oncallScheduleService;

	namespace = `oncall/${workspaceUrlPrefix(true)}`;

	get host() {
		return `${super.host}/${this.namespace}`;
	}

	handleResponse(status, headers, payload, requestData) {
		this.alertsService.isOcsTrialAccount = ("x-ocs-trial-limit-exceeded" in headers);
		return super.handleResponse(status, headers, payload, requestData);
	}

	urlForCreateRecord(modelName, snapshot) {
		const scheduleId = snapshot.adapterOptions["scheduleId"];
		return `${this.host}/schedules/${scheduleId}/escalation-policies`
	}

	urlForFindRecord(id, modelName, snapshot) {
		const scheduleId = snapshot.adapterOptions["scheduleId"];
		return `${this.host}/schedules/${scheduleId}/escalation-policies/${id}`
	}

	buildURL (modelName, id, snapshot, requestType) {
    if(requestType === 'epReorder') {
			return `${this.host}/schedules/${this.oncallScheduleService.reorderedListScheduleId}/escalation-policies/reorder`;
		}
    return super.buildURL(...arguments);
  }

	urlForQuery(query) {
		const scheduleId = query.scheduleId;
		delete query.scheduleId;
		return `${this.host}/schedules/${scheduleId}/escalation-policies`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		const scheduleId = snapshot.adapterOptions['scheduleId'];
		return `${this.host}/schedules/${scheduleId}/escalation-policies/${id}`;
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		const scheduleId = snapshot.adapterOptions['scheduleId'];
		return `${this.host}/schedules/${scheduleId}/escalation-policies/${id}`;
	}

}
