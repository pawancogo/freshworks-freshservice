import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { buildValidations, validator } from 'ember-cp-validations';

const Validations = buildValidations({
	tags: validator('custom-array-length-validator',{
		eleMaxLength: 50,
		attributeName: 'tags'
	}),
});

export default class AlertAction extends Fragment.extend(Validations) {
	/**
	 * @description: Notes field
	 * @type: String
	 */
	@attr('string') note;

	/**
	 * @description: Tags field
	 */
	@attr() tags;

	/**
	 * TODO::
	 * 1. Replace this 'group' attribute (type=object) with 'groupId' attribute (type=string|number)
	 * 2. 'group' can be a computed property in this fragment
	 * 3. New 'group' model to be created in the frontend
	 * 4. GET API response to have 'group' object as separate root level attribute along with 'alert_rule'. Backend change pending
	 * 5. Component to use the store peek method to get the saved group and use for autocomplete field pre filling on page load.
	 */
	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) group;

	@attr('string') subject;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) priority;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) impact;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) urgency;
	
	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) status;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) department;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) category;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) sub_category;

	@attr('raw', {
		defaultValue() {
			return null;
		}
	}) item_category;

	@attr('boolean', { defaultValue: false }) mark_as_resolved;

	@attr('number') ticket_type;

	@attr('number', { defaultValue: 0 }) incident_delay_timer;
}
