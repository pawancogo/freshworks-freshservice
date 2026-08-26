import AuthResponseHandlerAdapter from './auth-response-handler';
import { AMS_NAMESPACE } from 'freshservice/constants/ams/common';

export default class AlertLogTableHeaderAdapter extends AuthResponseHandlerAdapter {
	headerPath = `${AMS_NAMESPACE}/alert-logs/headers`;

	urlForUpdateRecord() {
		return `${super.host}/${this.headerPath}`;
	}

	urlForQuery() {
		return `${super.host}/${this.headerPath}`;
	}
}
