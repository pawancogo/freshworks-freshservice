import ApplicationAdapter from './application';
import DS from 'ember-data';
const { InvalidError } = DS;
import { openUrl } from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class Dashboard extends ApplicationAdapter {
	defaultDashboardUrl = `${this.host}/dashboards/default`;

	isDefaultDashboard(snapshot) {
		return snapshot.attributes().isShared === false || (snapshot.adapterOptions && snapshot.adapterOptions.defaultDashboard);
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		return this.isDefaultDashboard(snapshot) ? this.defaultDashboardUrl : this._buildURL(modelName, id);
  }

	urlForFindRecord(id, modelName, snapshot) {
		return this.isDefaultDashboard(snapshot) ? this.defaultDashboardUrl : this._buildURL(modelName, id);
	}

	handleResponse(status, headers, payload) {
		if (status === HTTP_STATUS_CODES.Forbidden && payload?.code === 'access_denied') {
			return new InvalidError([{ status: `${status}`, code: payload.code, detail: payload }]);
		}
		return super.handleResponse(...arguments);
	}

	whenUnauthorized(payload) {
		if(payload.code === 'invalid_credentials') {
			openUrl('/logout');
		}
		return new InvalidError([{ code: payload.code }]); // will be handled in the component
	}
}
