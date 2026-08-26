import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { inject as service } from '@ember/service';
import moment from 'moment';
import timeZoneMap from 'freshservice/constants/date-time';

export default class IncidentNotificationSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	
	@service currentUser;
	
	normalizeResponse(store, primaryModelClass, payload) {
		//Convert the time from UTC to agent specific time.
		this.updateNotificationDate(payload, 'group_notifications');
		this.updateNotificationDate(payload, 'agent_notifications');
		return super.normalizeResponse(...arguments);
	}
	
	updateNotificationDate(payload, notificationType) {
		payload.incident_notifications[notificationType] = payload.incident_notifications[notificationType].map(notification => {
			this.convertToAgentTimezone(notification);
			return notification;
		});
	}
	
	convertToAgentTimezone(notification) {
		['acknowledgedAt', 'updatedAt'].forEach(dateProperty => {
			if(notification[dateProperty]) {
				notification[dateProperty] = moment.tz(notification[dateProperty], timeZoneMap[this.currentUser.timeZone]).format();
			}
		});
	}

}
