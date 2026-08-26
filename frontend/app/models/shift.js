import Model, { attr } from '@ember-data/model';
import { computed } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import { belongsTo, hasMany } from 'ember-data/relationships';
import moment from 'moment';
import Copyable from 'ember-data-copyable';
import { memberAction } from 'ember-api-actions';

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', {
				presence: true,
				ignoreBlank: true
			}),
			validator('length', {
				min: 1,
				max: 255
			}),
			validator('no-html')
		]
	},
	timezone: validator('presence', true),
	startDate: {
		validators: [
			validator('presence', true),
			validator('date', {
				before: computed('model.{startDate,endDate}', function() {
					if(!this.model.endDate || (moment(this.model.endDate).isAfter(this.model.startDate))) return false;
					else return true
				}),
				message(type, value, obj ) {
					if (type === 'before') {
						obj.messageKey = 'fs.oncall_schedule.shift.before_end_date'
					}
				}
			})
		]
	},
	rosters: validator('presence', true),
});

export default class ShiftModel extends Model.extend(Copyable, Validations) {
	
	@attr('string') name;
	@attr('string') description;
	@attr('string') timezone;
	@attr('string') status;
	@attr('date', {
		defaultValue() {
			//lang is important because we need not to send the date in other language to an api when we are in other lang
			return moment().lang('en').format("YYYY-MM-DDT00:00:00.000");
		}
	}) startDate;
	@attr('date') endDate;
	@belongsTo('schedule') schedule;
	@hasMany('roster', { async: false }) rosters;
	
	override = memberAction({
		path: 'rosters/override',
		type: 'put',
		urlType: 'override',
		before(shift) {
			const serializedShift = shift.serialize();
			const shiftEventOverride = {
				name: serializedShift.name,
				rosters: []
			}
			serializedShift.rosters.forEach(roster => {
				if(roster.shift_event_overrides.length) {
					shiftEventOverride.rosters.push({
						roster_type: roster.roster_type,
						id: roster.id,
						shift_event_overrides: roster.shift_event_overrides
					});
				}
			});
			return shiftEventOverride;
		}
	});

	createShiftReminderPreferences = memberAction({
		path: 'reminder-preferences',
		type: 'post',
		urlType: 'reminder-preferences',
		before(shift, reminderPreferences) {
			return reminderPreferences;
		}
	});

	updateShiftReminderPreferences = memberAction({
		path: 'reminder-preferences',
		type: 'put',
		urlType: 'reminder-preferences',
		before(shift, reminderPreferences) {
			return reminderPreferences;
		}
	});

	getShiftReminderPreferences = memberAction({
		path: 'reminder-preferences',
		type: 'get',
		urlType: 'reminder-preferences'
	});

	getDefaultReminderPreferences = memberAction({
		path: 'reminder-preferences/default',
		type: 'get',
		urlType: 'default-reminder-preferences'
	});

}
