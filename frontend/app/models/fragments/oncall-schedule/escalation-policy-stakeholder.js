import { attr } from '@ember-data/model';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import Fragment from 'ember-data-model-fragments/fragment';
import { buildValidations, validator } from 'ember-cp-validations';

import {
	STAKEHOLDER_NOTIFY_IN_MINS,
	NOTIFIER_COUNT,
} from 'freshservice/constants/admin/itom/escalation-policy-form';

const Validations = buildValidations({
	notify_interval: validator('number', {
		allowString: true,
		gte: STAKEHOLDER_NOTIFY_IN_MINS.MIN,
		lte: STAKEHOLDER_NOTIFY_IN_MINS.MAX,
	}),
	channels: validator('presence', {
		presence: true,
		// eslint-disable-next-line ember/require-computed-macros, ember/require-computed-property-dependencies 
		disabled: computed('model.notifiers', function () {
			return !this.model.notifiers?.length;
		}),
	}),
	notifiers: [
		validator('presence', {
			presence: true,
			// eslint-disable-next-line ember/require-computed-macros, ember/require-computed-property-dependencies 
			disabled: computed('model.channels', function () {
				return this.model.isChannelsEmpty;
			}),
		}),
		validator('length', {
			min: NOTIFIER_COUNT.STAKEHOLDERS.min,
			max: NOTIFIER_COUNT.STAKEHOLDERS.max,
			messageKey: 'fs.oncall_schedule.ep.show.ep.max_notifier',
			// eslint-disable-next-line ember/require-computed-macros, ember/require-computed-property-dependencies
			disabled: computed('model.channels', function () {
				return this.model.isChannelsEmpty;
			}),
		}),
	],
});
export default class EscalationPolicyStakeholderFragment extends Fragment.extend(
	Validations
) {
	@attr('number', {	defaultValue: 0 }) notify_interval;
	@attr('raw', { defaultValue() { return []; } }) channels;
	@attr('raw', { defaultValue() { return []; } }) notifiers;

	get isChannelsEmpty() {
		return this.channels.length === 0;
	}

}
