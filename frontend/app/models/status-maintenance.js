import { attr, belongsTo, hasMany } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { MAINTENANCE_STATUSES_ID_DETAILS_MAP } from 'freshservice/constants/app-components/status-page';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed, get } from '@ember/object';
import { A } from '@ember/array';
import TrackRelationshipBase from './base/track-relationship-base';
import moment from 'moment';
import { MAINTENANCE_REMINDERS, STATUS_MAINTENANCE_STATUS } from 'freshservice/constants/admin/status-page/maintenance';

/* eslint-disable ember/no-computed-properties-in-native-classes -- ember-cp-validations iso-date options */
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
	startedAt: {
		validators: [
			validator('presence', {
				presence: true,
				ignoreBlank: true
			}),
			// If maintenanceWindow is present and maintenanceWindow startDate is in future, at that time the status-maintenance startedAt value should be equal greater than maintenanceWindow startTime.
			// If maintenanceWindow is present and maintenanceWindow startDate is in past, at that time the status-maintenance startedAt value should be equal greater current time.
			// If maintenanceWindow is not present, at that time the status-maintenance startedAt value should be equal greater current time.
			// While editing status-maintenance, if startDate is not changed then validation is disabled.
			validator('iso-date', {
				onOrAfter: computed('model.maintenanceWindow.startTime', function () {
					// eslint-disable-next-line ember/no-get
					const maintenanceWindowStartTime = get(this, 'model.maintenanceWindow.startTime');
					return maintenanceWindowStartTime && moment(maintenanceWindowStartTime).isAfter(moment()) ? maintenanceWindowStartTime : 'now';
				}),
				disabled: computed('model.{isNew,startedAt}', function () {
					return !this.model.isNew && !this.model.changedAttributes()['startedAt'];
				}),
				precision: 'time'
			})
		]
	},
	endedAt: {
		validators: [
			validator('presence', {
				presence: true,
				ignoreBlank: true
			}),
			validator('iso-date', {
				after: computed.reads('model.startedAt'),
				precision: 'time'
			})
		]
	}
});
/* eslint-enable ember/no-computed-properties-in-native-classes */

export default class StatusMaintenanceModel extends TrackRelationshipBase.extend(Validations) {
	@attr('string') title;
	@attr('string') description;
	@attr('number') userId;
	@attr('string') humanDisplayId;
	@attr('number') status; // add default value
	@attr('iso-date', { readOnly: true }) createdAt;
	@attr('iso-date', { readOnly: true }) updatedAt;
	@attr('iso-date') postedOn;
	@attr('iso-date') startedAt;
	@attr('iso-date') endedAt;
	@attr('boolean') skipAutoCloseOnEndDate;
	@attr('array') notify_channels;
	@hasMany('status-maintenance-notification') notifications;

	@belongsTo('agent') user;

	@belongsTo('status-page', { inverse: 'maintenances' }) statusPage;
	@belongsTo('maintenance-window', { inverse: 'statusPageRef' }) maintenanceWindow;

	@hasMany('status-service') impactedServices;
	@hasMany('status-update', { inverse: 'maintenance' }) maintenanceUpdates;

	get statusDetails() {
    return MAINTENANCE_STATUSES_ID_DETAILS_MAP[this.status];
  }

	get isCompleted() {
		return this.status === STATUS_MAINTENANCE_STATUS.COMPLETED;
	}

	//TODO:ITOM:SM: Revisit set/get notifyOptionsList
	get notifyOptionsList() {
		let notifyOptionsAttributes = [
			MAINTENANCE_REMINDERS.BEFORE_ONE_DAY,
			MAINTENANCE_REMINDERS.BEFORE_ONE_HOUR,
			MAINTENANCE_REMINDERS.ON_START,
			MAINTENANCE_REMINDERS.ON_COMPLETE
		];
		return notifyOptionsAttributes.reduce((acc, attribute) => {
			if (this.notifications.get(attribute)) {
				acc.pushObject(attribute);
			}
			return acc;
		}, A([]));
	}

	set notifyOptionsList(newNotifyOptionsList) {
		let notifyOptionsAttributes = [
			MAINTENANCE_REMINDERS.BEFORE_ONE_DAY,
			MAINTENANCE_REMINDERS.BEFORE_ONE_HOUR,
			MAINTENANCE_REMINDERS.ON_START,
			MAINTENANCE_REMINDERS.ON_COMPLETE
		];
		notifyOptionsAttributes.forEach((attribute) => {
			let value = newNotifyOptionsList.some((option) => option === attribute);
			this.notifications.set(attribute, value);
		});
	}

	get statusPageId() {
		return this.statusPage?.get('id');
	}
}