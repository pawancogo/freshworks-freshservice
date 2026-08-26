import ApplicationSerializer from './application';
import v4 from 'uuid/v4';

export default class AlertLogSerializer extends ApplicationSerializer {
	normalizeQueryResponse (store, primaryModelClass, payload /**, id, requestType */) {
		// hypertrail doesn't give unique id for each record, ember model requires id to be present
		payload.logs.map(log => (log.id = v4()) && log);

		// model expects logs to be inside alertLogs
		payload.alertLogs = [...payload.logs];

		delete payload.logs;

		return super.normalizeQueryResponse(...arguments);
	}
}
