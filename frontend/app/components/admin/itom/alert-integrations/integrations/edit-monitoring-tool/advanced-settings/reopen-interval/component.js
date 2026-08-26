import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import EmberObject, { action, set, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { REOPEN_INTERVAL_LIMITS, REOPEN_INTERVAL_TYPES } from 'freshservice/constants/ams/integration';
import translatePaths from 'freshservice/utils/translate-path-value';

export default class AdminItomAlertIntegrationsAdvancedSettingsReOpenIntervalComponent extends Component {

	dropDownChoices = REOPEN_INTERVAL_TYPES;
	selectedChoice;

	@service intl;

	@tracked isHours;
	@tracked reopenInterval;


	get reOpenIntervalLimits() {
		return this.isHours ? REOPEN_INTERVAL_LIMITS.HOURS : REOPEN_INTERVAL_LIMITS.MINUTES;
	}

	/**
	 * it creates a set of validations using the buildValidations function.
	 * These validations include a reopen_interval validation, which checks if a number is within a certain range based on the value of model.multiplier.
	 * The reopenInterval property of the class is then extended with these validations using EmberObject.extend().reopen().
	 * Finally, an instance of the extended reopenInterval is created and returned.
	 */
	buildIntervalValidations() {
		const validations = buildValidations({
			reopen_interval: validator('number', {
				allowString: true,
				integer: true,
				gte: computed('model.multiplier', function () {
					if (this.model.multiplier === 60) {
						return REOPEN_INTERVAL_LIMITS.HOURS.MIN;
					}
					return REOPEN_INTERVAL_LIMITS.MINUTES.MIN
				}),
				lte: computed('model.multiplier', function () {
					if (this.model.multiplier === 60) {
						return REOPEN_INTERVAL_LIMITS.HOURS.MAX;
					}
					return REOPEN_INTERVAL_LIMITS.MINUTES.MAX;
				}),
				dependentKeys: ['model.multiplier'],
			}),
			multiplier: validator('number'),
		});
		// eslint-disable-next-line ember/no-classic-classes
		this.reopenInterval = EmberObject.extend({ ...this.reopenInterval })
			.reopen(validations)
			.create(getOwner(this).ownerInjection());
	}

/**
 * This function updates the reopenInterval property based on the value of advancedSettingsData.reopen_interval.
 * If reopen_interval is greater than 59, it sets isHours to true.
 * It then assigns the appropriate value to selectedChoice based on the value of isHours.
 * Finally, it performs calculations on reopen_interval and selectedChoice.multiplier,
 * updates reopen_interval, and calls the buildIntervalValidations function.
 */
	mapReOpenIntervalTime() {
		set(this, 'isHours', this.args.advancedSettingsData.reopen_interval > REOPEN_INTERVAL_LIMITS.MINUTES.MAX);
		this.reopenInterval = this.args.advancedSettingsData;
		this.selectedChoice = this.isHours ? this.dropDownChoices[1] : this.dropDownChoices[0];
		this.reopenInterval.reopen_interval /= this.selectedChoice.multiplier;
		this.reopenInterval.multiplier = this.selectedChoice.multiplier;
		this.buildIntervalValidations();
	}
	constructor() {
		super(...arguments);
		translatePaths(this.dropDownChoices, this.intl);
		this.mapReOpenIntervalTime();
	}

	@action
	onUpdateReOpenInterval() {
		const [,fieldName,value] = arguments;
		set(this.reopenInterval, fieldName, value);
		this.args.updateReopenInterval(this.reopenInterval);
	}

	@action
	onUpdateIntervalType() {
		const [,,intervalType] = arguments;
		set(this, 'isHours', intervalType.multiplier === 60);
		set(this.reopenInterval, 'multiplier', intervalType.multiplier);
		this.args.updateReopenInterval(this.reopenInterval);
	}
}
