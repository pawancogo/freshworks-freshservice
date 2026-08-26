import Model, { attr, belongsTo, hasMany } from '@ember-data/model';
import { computed } from '@ember/object';
import { inject as service } from '@ember/service';
import Copyable from 'ember-data-copyable';
import { buildValidations, validator } from 'ember-cp-validations';
import { memberAction } from 'ember-api-actions';

import { fragment, fragmentArray } from 'ember-data-model-fragments/attributes';
import {
	EP_REPEAT_COUNT,
	NOTIFY_INTERVAL_IN_MINS,
	EP_NOTIFIER_TYPES,
} from 'freshservice/constants/admin/itom/escalation-policy-form';
import { CONDITION_MATCH } from 'freshservice/constants/admin/itom/escalation-policy-condition';

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', { min: 1, max: 255 }),
			validator('inline', {
				volatile: true,
				dependentKeys: ['model.schedule.escalationPolicies.@each.name'],
				validate(value, options, model) {
					return !model.schedule.get('escalationPolicies').any((ep) => {
						return ep.id !== model.id && ep.name === model.name;
					}) || model.intl.t('fs.oncall_schedule.ep.show.duplicate_name');
				},
			}),
			validator('no-html')
		],
	},
	repeatCount: [
		validator('number', {
			allowString: true,
			gte: EP_REPEAT_COUNT.MIN,
			lte: EP_REPEAT_COUNT.MAX,
		}),
	],
	conditionType: [validator('presence', true)],
	stakeholders: validator('inline', {
		volatile: true,
		dependentKeys: ['model.stakeholders.validations.isValid'],
		validate(value, options, model) {
			return model.stakeholders.validations.isValid;
		},
	}),
	escalationPolicyPaths: validator('inline', {
		volatile: true,
		dependentKeys: ['model.escalationPolicyPaths.@each.isValidationsValid'],
		validate(value, options, model) {
			return model.escalationPolicyPaths.every((path) => path.validations.isValid);
		},
	}),
	conditions: validator('inline', {
		volatile: true,
		dependentKeys: ['model.conditions.@each.isValidationsValid'],
		validate(value, options, model) {
			//Skip the subfield validation on Nested fields.
			return model.conditions.every((condition) => condition.isSubField || (condition.validations.isValid));
		},
	}),
	shiftIds: [validator('presence', true)],
	totalInterval: [
		validator('presence', true),
		validator('number', {
			allowString: true,
			gte: 0,
			lte: NOTIFY_INTERVAL_IN_MINS.ONE_DAY,
		}),
	],
});

export default class OnCallEscalationPolicyModel extends Model.extend(
	Copyable,
	Validations
) {
	@service('oncall-schedule') oncallScheduleService;
	@service intl;

	@attr('string') name;
	@attr('string') status;
	@attr('number') rank;
	@attr('number', { defaultValue() { return EP_REPEAT_COUNT.DEFAULT; } }) repeatCount;
	@attr('number', { defaultValue() { return CONDITION_MATCH.ALL; } }) conditionType;

	@fragment('fragments/oncall-schedule/escalation-policy-stakeholder', { defaultValue() { return {}; }}) stakeholders;
	@fragmentArray('fragments/oncall-schedule/escalation-policy-path', { defaultValue() { return []; }}) escalationPolicyPaths;
	@fragmentArray('fragments/oncall-schedule/escalation-policy-condition', { defaultValue() { return []; }}) conditions;

	@hasMany('shift') shifts;
	@attr('raw', { defaultValue() { return []; } }) shiftIds;

	@belongsTo('schedule', {inverse: 'escalationPolicies'}) schedule;

	@computed('escalationPolicyPaths.@each.notify_interval')
	get totalInterval() {
		const epPathInterval = this.escalationPolicyPaths.reduce((acc, path) => {
			return +path.notify_interval + acc;
		}, 0);
		return epPathInterval;
	}

	get invalidPhUsers() {
		const epInvalidUsers = this.escalationPolicyPaths.reduce((acc, path) => {
			const invalidUsersForPath = path.escalation_policy_path_notifiers?.reduce((acc, notifier) => {
				const invalidUsers = notifier.notifier_type === EP_NOTIFIER_TYPES.SHIFT_ROSTER
					? []
					: this.findInvalidPhoneNumberUsers([notifier.notifier]);
				return acc.concat(invalidUsers);
			}, []) || [];
			return acc.concat(invalidUsersForPath);
		}, []);
		const shInvalidUsers = this.findInvalidPhoneNumberUsers(this.stakeholders.notifiers);
		return [...epInvalidUsers, ...shInvalidUsers];
	}

	get copyableOptions() {
		return { ignoreAttributes: ['schedule', 'shifts'] };
	}

	findInvalidPhoneNumberUsers(notifiers=[]) {
		return notifiers?.reduce((acc, notifier) => {
			if (notifier) {
				const isValid = notifier && this.oncallScheduleService.isValidUserContact(notifier);
				if (!isValid) {
					acc.push(notifier);
				}
			}
			return acc;
		}, []) || [];
	}

	reorder = memberAction({
		path: '',
		type: 'put',
		urlType: 'epReorder',
		before(attributes) {
			return attributes;
		},
	});
}
