import { A } from '@ember/array';
import { buildValidations, validator } from 'ember-cp-validations';
import DS from 'ember-data';
import Fragment from 'ember-data-model-fragments/fragment';

const { attr } = DS;
const severities = ['critical', 'error', 'warning', 'ok'];

const severityValidations = severities.reduce((validations, severity) => {
	const otherSeverities = severities.filter(s => s !== severity).join(',');
	validations[severity] = validator('severity-mapping-validator', { dependentKeys: [`model.{${otherSeverities}}`], attributeName: severity });
	return validations;
}, {});

const Validations = buildValidations(severityValidations);

export default class SeverityMapping extends Fragment.extend(Validations) {
	/**
	 *  @description:	Integration tool specific severity state maps
	 *  @type: Array of strings
	 */
	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) critical;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) error;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) warning;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) ok;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) mandatoryFields;
}
