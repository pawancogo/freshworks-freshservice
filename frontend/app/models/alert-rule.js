import DS from 'ember-data';
import { buildValidations, validator } from 'ember-cp-validations';
import { fragment, fragmentArray } from 'ember-data-model-fragments/attributes';
import Copyable from 'ember-data-copyable';

const { Model, attr } = DS;

const Validations = buildValidations({
	name: validator('presence', true)
});

export default class AlertRuleModel extends Model.extend(Copyable, Validations) {

	/**
	 * @description: Name of the alert rule
	 * @type: String
	 */
	@attr('string') name;

	/**
	 * @description: Description of the alert rule
	 * @type: String
	 */
	@attr('string') description;


	/**
	 * @description: Condition type to exexute the rules (ALL(0) or ANY(1))
	 * @type: number
	 */
	@attr('string', { defaultValue: 'all' })  condition_match_criteria;

	/**
	 * @description: Precedence of the alert rule
	 * @type: Number
	 */
	@attr('number') precedence;

	@fragmentArray('fragments/alert-rule/condition', {
		defaultValue: [{
			'property': 'resource',
			'operator': 'contains',
			'value'   : null
		}]
	}) incidentCreateRule;

	@fragment('fragments/alert-rule/alert-action', {
		defaultValue: {
			note: null,
			tags: []
		}
	}) actions;

	/**
	 * @description: Active state indicator
	 * @type: Boolean
	 */
	@attr('boolean') active;

	// eslint-disable-next-line ember/avoid-leaking-state-in-ember-objects
	get copyableOptions() {
		return { ignoreAttributes: [
			'precedence',
			'active',
			'incidentCreateRule',
			'actions'
		]}
	}

}
