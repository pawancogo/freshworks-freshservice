import { attr, belongsTo, hasMany } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { inject as service } from '@ember/service';
import { INCIDENT_STATUSES_ID_DETAILS_MAP } from 'freshservice/constants/app-components/status-page';
import { SERVICE_INCIDENT_STATUS } from 'freshservice/constants/admin/status-page/common';

import TrackRelationshipBase from './base/track-relationship-base';

const Validations = buildValidations({
	title: [
		validator('presence', {
			presence: true,
			ignoreBlank: true
		}),
		validator('length', {
			min: 1,
			max: 255
		})
	],
	description: [
		validator('presence', {
			presence: true,
			ignoreBlank: true
		}),
		validator('length', {
			min: 1,
			max: 4096
		})
	],
	startedAt: [
		validator('presence', true),
		validator('iso-date', {
			onOrBefore: 'now',
			precision: 'time',
			message: (type, value, context) => {
				if (type === 'onOrBefore') {
					context.messageKey = 'fs.status_page.tickets.widget.incident.validation.start_on_invalid';
				}
			}
		})
	]
});

export default class StatusIncidentModel extends TrackRelationshipBase.extend(Validations) {
	@service intl;

	@attr('string') title;
	@attr('string') description;
	@attr('string') humanDisplayId;
	// StatusPage Incident status - (1 - Ongoing, 2 - Resolved)
	@attr('number', { defaultValue: 0 }) status;
	@attr('iso-date', { readOnly: true }) createdAt;
	@attr('iso-date', { readOnly: true }) updatedAt;
	@attr('iso-date') startedAt;
	@attr('iso-date') endedAt;
	@attr('number', { readOnly: true }) duration;
	@attr('number') userId;
	@attr('array') notify_channels;

	@belongsTo('agent') user;

	@belongsTo('status-page', { inverse: 'incidents' }) statusPage;

	@belongsTo('ticket', { inverse: 'statusPageRef' }) ticket;

	@hasMany('status-update', { inverse: 'incident' }) incidentUpdates;

	@hasMany('status-service') impactedServices;

	get statusDetails() {
		return INCIDENT_STATUSES_ID_DETAILS_MAP[this.status];
	}

	get isResolved() {
		return this.status === SERVICE_INCIDENT_STATUS.RESOLVED;
	}

	get statusPageId() {
		return this.statusPage?.get('id');
	}
}
