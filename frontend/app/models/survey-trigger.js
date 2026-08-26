import Model, { attr, belongsTo } from '@ember-data/model';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { reads } from '@ember/object/computed';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { buildValidations, validator } from "ember-cp-validations";
import { INTERVAL_MAX_LIMITS, OCCURRENCE_MAX_LIMITS } from 'freshservice/constants/triggers/form';
import { inject as service } from '@ember/service';
import { memberAction } from "ember-api-actions";

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', { min: 1, max: 255 })
		]
	},
	description: validator('length', { max: 1000 }),
	surveyId: validator('presence', true),
	event: validator('presence', true),
	audience: validator('presence', true),
	'schedule.interval': [
		validator('number', {
			allowString: true,
			integer: true,
			gte: 1,
			lte: computed('model.schedule.frequency', function () {
				return INTERVAL_MAX_LIMITS()[this.model.schedule.frequency];
			}),
			// eslint-disable-next-line ember/require-computed-property-dependencies
			message: computed('model.schedule.frequency', function () {
				const limit = INTERVAL_MAX_LIMITS()[this.model.schedule.frequency];
				return this.model.intl.t('fs.surveys.errors.limit_field_error', { value: limit })
			})
		}),
	],
	'schedule.start_date': validator('presence', true),
	'schedule.day_list': validator('presence', {
		presence: true,
		disabled: computed('model.schedule.frequency', function() {
			return this.model.schedule.frequency !== 'weeks';
		}),
	}),
	'schedule.ends_after': [
		validator('number', {
			allowString: true,
			integer: true,
			gte: 1, 
			lte: computed('model.schedule.frequency', function () {
				return OCCURRENCE_MAX_LIMITS[this.model.schedule.frequency];
			}),
			// eslint-disable-next-line ember/require-computed-property-dependencies
			message: computed('model.schedule.frequency', function () {
				const limit = OCCURRENCE_MAX_LIMITS[this.model.schedule.frequency];
				return this.model.intl.t('fs.surveys.errors.limit_field_error', { value: limit })
			}),
		}),
		validator('presence', {
			presence: true,
			disabled: computed('model.scheduleEnds', function () {
				return this.model.scheduleEnds !== 'after';
			}),
			message: function() {
				return this.model.intl.t('fs.validation.field_required');
			}
		})
	],
	'schedule.end_date': [
		validator('iso-date', {
			after: reads('model.schedule.start_date')
		}),
		validator('presence', {
			presence: true,
			disabled: computed('model.scheduleEnds', function () {
				return this.model.scheduleEnds !== 'on';
			}),
			message: function() {
				return this.model.intl.t('fs.validation.field_required');
			}
		})
	],
	'reminderDays.0': [
		validator('number', {
			gte: 1,
			lte: 90,
			integer: true,
			message: function() {
				return this.model.intl.t('fs.surveys.errors.first_reminder_error');
			}
		})
	],

	'reminderDays.1': [
		validator('number', {
			gt: computed('model.reminderDays.0', function () {
				return this.model.reminderDays?.[0];
			}),
			lte: 90,
			integer: true,
			message: function() {
				return this.model.intl.t('fs.surveys.errors.second_reminder_error');
			}
		})
	],
	'reminderDays.2': [
		validator('number', {
			gt: computed('model.reminderDays.1', function () {
				return this.model.reminderDays?.[1];
			}),
			lte: 90,
			integer: true,
			message: function() {
				return this.model.intl.t('fs.surveys.errors.third_reminder_error');
			}
		})
	],
	'regulate.count' : [
		validator('number', {
			gte: 1,
			lte: 100,
			integer: true,
			message: function() {
				return this.model.intl.t('fs.surveys.errors.limit_field_error', { value: 100 });
			}
		})
	],
	'regulate.expiry' : [
		validator('number', {
			gte: 1,
			lte: 365,
			integer: true,
			message: function() {
				return this.model.intl.t('fs.surveys.errors.limit_field_error', { value: 365 });
			}
		})
	],
	'surveyLinkExpiryInDays' : [
		validator('number', {
			gte: 1,
			lte: 365,
			integer: true,
			message: function() {
				return this.model.intl.t('fs.surveys.errors.limit_field_error', { value: 365 });
			}
		})
	]
});

export default class SurveyTrigger extends Model.extend(Validations) {
	@service intl;

	@attr('string') name;
	@attr('string') description;
	@attr('number', { defaultValue: 1 }) triggerType;
	@attr("string") surveyId;
	@attr('string') workspaceId;
	@attr("string") createdByName;
	@attr("string") createdAt;
	@attr("boolean") active;
	@attr('number') position;
	@attr('number') surveyLinkExpiryInDays;

	@attr('raw', {
		defaultValue() {
			return []
		}
	}) reminderDays;

	@attr('raw') event;
	@attr('raw') schedule;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) conditionData;

	@attr('raw') audience;
	@attr('raw') channels;
	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) regulate;

	@belongsTo('survey', { async: false }) survey;

	quickAssign = memberAction({
		path: 'quick-assign',
		type: 'PATCH',
		after({ survey_trigger }) {
			return { survey_trigger: { id: survey_trigger.id, active: survey_trigger.active } };
		}
	});
}
