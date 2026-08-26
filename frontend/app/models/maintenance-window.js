import Model, { attr, belongsTo } from '@ember-data/model';
import { memberAction } from 'ember-api-actions';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

export default class MaintenanceWindowModel extends Model {
	@service moment;

  @attr('string') name;
	@attr('string') description;
	@attr('boolean') locked;
	@attr('iso-date', { readOnly: true }) createdAt;
	@attr('iso-date', { readOnly: true }) updatedAt;
	@attr('iso-date') startTime;
	@attr('iso-date') endTime;
	@attr("number") statusPageRefId;
	@attr("number") workspaceId;
	@attr('boolean', { defaultValue: false }) alertSuppression;

	@belongsTo('status-maintenance', { inverse: 'maintenanceWindow'}) statusPageRef;

	getImpactedServices = memberAction({
		'path': 'impacted-services',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	get formattedStartTime() {
		return TimeUtil.formatDate(this.startTime, 'ddd, D MMM YYYY, h:mm A', this.moment);
	}

	get formattedEndTime() {
		return TimeUtil.formatDate(this.endTime, 'ddd, D MMM YYYY, h:mm A', this.moment);
	}

	get displayId() {
		return `#MW-${this.id}`;
	}

	get detailsPageUrl() {
		return `/itil/maintenance_windows/${this.id}`;
	}
}
