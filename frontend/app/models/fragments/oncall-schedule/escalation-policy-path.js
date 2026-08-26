import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { buildValidations, validator } from 'ember-cp-validations';
import { reads } from 'macro-decorators';

import {
	NOTIFY_INTERVAL_IN_MINS,
	NOTIFIER_COUNT,
} from 'freshservice/constants/admin/itom/escalation-policy-form';

const Validations = buildValidations({
	notify_interval: validator('number', {
		allowString: true,
		gte: 0,
		lte: NOTIFY_INTERVAL_IN_MINS.ONE_DAY,
	}),
	channels: validator('presence', { presence: true }),
	escalation_policy_path_notifiers: [
		validator('presence', {
			presence: true,
		}),
		validator('length', {
			min: NOTIFIER_COUNT.ESCALATION_PATH.min,
			max: NOTIFIER_COUNT.ESCALATION_PATH.max,
			messageKey: 'fs.oncall_schedule.ep.show.ep.max_notifier',
		}),
	],
});

export default class EscalationPolicyPathFragment extends Fragment.extend( Validations ) {

	@reads('validations.isValid') isValidationsValid;

	@attr('string') _id;
	@attr('number') level;
	@attr('number') position;
	@attr('number', {
		defaultValue: 0,
	}) notify_interval;
	@attr('raw', { defaultValue() { return []; } }) channels;

	@attr('raw', { defaultValue() { return []; } }) escalation_policy_path_notifiers;

}
