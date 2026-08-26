import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { fragmentArray } from 'ember-data-model-fragments/attributes';

export default class EscalationLevel extends Fragment {

	/**
	 * @description: The `id` renamed to `_id`
	 * @type: number
	 */
	@attr('number', {
		defaultValue() {
			return null;
		}
	}) _id;

	/**
	 * @description: Notification hierarchy level 
	 * @type: number
	 */
	@attr('number', {
		defaultValue() {
			return null;
		}
	}) level;

	/**
	 * @description: Array of escalation levels
	 * @type: Array of fragment escalation_level_notifiers
	 */
	@fragmentArray('fragments/oncall-schedule/escalation-level-notifier') escalation_level_notifiers;

}
