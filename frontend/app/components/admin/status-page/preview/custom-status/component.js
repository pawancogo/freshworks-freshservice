import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { CUSTOM_STATUS_CONTENT } from 'freshservice/constants/admin/status-page/preview';

export default class AdminStatusPagePreviewActivitySectionComponent extends Component {
	customStatusContent = CUSTOM_STATUS_CONTENT;

	@service moment;
	@service store;
	@service('status-page') statusPageService;
	status = this.store.createRecord('statusPage/disruptionStatus');

	get updateStatuses() {
		const { incidentStatuses, maintenanceStatuses } = this.statusPageService.statusGroups;
		const { headers, titleIncidentId, titleMaintenanceId, caption, titleDescription, description } =
			this.customStatusContent;
		return [
			{
				header: headers.incidentHeader,
				title: titleIncidentId,
				titleDescription: titleDescription.incident,
				description: description.incident,
				caption: incidentStatuses.length
					? caption.customStatus
					: caption.noCustomStatus,
				data: incidentStatuses.length ? incidentStatuses : [this.status],
			},
			{
				header: headers.maintenanceHeader,
				title: titleMaintenanceId,
				titleDescription: titleDescription.maintenance, 
				description: description.maintenance,
				caption: maintenanceStatuses.length
					? caption.customStatus
					: caption.noCustomStatus,
				data: maintenanceStatuses.length ? maintenanceStatuses : [this.status],
			},
		];
	}

	get startedOn() {
		return TimeUtil.formatDate(new Date(), 'MMM DD, hh:mm a z', this.moment);
	}
}
