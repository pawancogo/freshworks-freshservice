import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { array } from 'ember-data-model-fragments/attributes';

export default class Stakeholder extends Fragment {

	/**
	 * @description: After number of mins the notification will send to stackholders
	 * @type: number
	 */
	@attr('number', {
		defaultValue() {
			return 0;
		}
	}) notify_interval;

	/**
	 * @description: Array of Notifiees IDs
	 * @type: number
	 */
	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) notifiers;

	/**
	 * @description: Array of channels
	 * @type: string
	 */
	@array('number', {
		defaultValue() {
			return [];
		}
	}) channels;

}
