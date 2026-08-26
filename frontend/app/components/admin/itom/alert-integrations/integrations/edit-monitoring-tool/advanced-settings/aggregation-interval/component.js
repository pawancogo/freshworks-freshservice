import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import EmberObject, { action, set } from '@ember/object';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { AGGREGATION_INTERVAL_LIMITS } from 'freshservice/constants/ams/integration';

class FormScope {
	@tracked showErrorMessage = true;
}
export default class AdminItomAlertIntegrationsAdvancedSettingsComponent extends Component {

	aggregationIntervalLimits = AGGREGATION_INTERVAL_LIMITS;

	@tracked advancedSettings;
	@tracked formScope = new FormScope();

	buildAggregationValidations() {
		const validations = buildValidations({
			aggregation_interval: validator('number', {
				allowString: true,
				integer: true,
				gte: this.aggregationIntervalLimits.MIN,
				lte: this.aggregationIntervalLimits.MAX,
			}),
		});
		// eslint-disable-next-line
		this.advancedSettings = EmberObject.extend({ ...this.advancedSettings })
			.reopen(validations)
			.create(getOwner(this).ownerInjection());
	}

	constructor() {
		super(...arguments);
		this.advancedSettings = this.args.advancedSettingsData;
		this.buildAggregationValidations();
	}

	@action
	onUpdateAggregationInterval(_model, fieldName, value) {
		set(this.advancedSettings, fieldName, value);
		this.args.updateAggregationInterval(this.advancedSettings);
	}
}
