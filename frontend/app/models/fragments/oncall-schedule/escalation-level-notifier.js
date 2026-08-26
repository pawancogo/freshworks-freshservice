import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';

export default class EscalationLevelNotifier extends Fragment {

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
	 * @description: Array of Notifiees IDs
	 * @type: number
	 */
	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) user;

	/**
	 * @description: Notifier type - Roster member group or Agent or Group
	 * @type: string
	 */
	@attr('number', {
		defaultValue() {
			return null;
		}
	}) notifier_type;

	/**
	 * @description: Position of display
	 * @type: number
	 */
	@attr('number', {
		defaultValue() {
			return null;
		}
	}) roster_type;

}
