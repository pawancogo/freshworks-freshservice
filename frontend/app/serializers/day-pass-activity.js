import ApplicationSerializer from './application';
import v4 from 'uuid/v4';

export default class DayPassActivitiesSerializer extends ApplicationSerializer {
	normalizeQueryResponse (store, primaryModelClass, payload , id, requestType ) {
		// hypertrail doesn't give unique id for each record, ember model requires id to be present
		const data = {
			dayPassActivities: payload.map(activity => (activity.id = v4()) && activity)
		}
		return super.normalizeQueryResponse(store, primaryModelClass, data, id, requestType);
	}
}
