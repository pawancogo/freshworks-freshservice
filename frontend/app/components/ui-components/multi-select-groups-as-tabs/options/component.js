/**
 * - Overwriting the options component for groups-users Dropdown
 *   to show the filtered Options based on the Selected Tab
 * - As we are overwriting only the options filtering and rest of the behaviour should be
 *   same as power-select/options component, we are extending the power-select's options
 *   component
 */

import optionsComponent from 'ember-power-select/components/power-select/options';
import { computed } from '@ember/object';
import { later } from '@ember/runloop';

export default optionsComponent.extend({
	selectedGroup: computed('options.[]', 'currentActiveTab', function () {
		return (
			(this.options || []).find((group) => {
				return group.id === this.currentActiveTab;
			}) || {}
		);
	}),

	// eslint-disable-next-line ember/require-computed-property-dependencies
	filteredOptions: computed('selectedGroup.options.[]', function () {
		let filteredOptions = this.selectedGroup.options || [];
		/**
		 * By default Power select highlights the first option of the results. But as here we
		 * show only the selected Tab options, changed the behaviour to highlight the selected Group's Options.
		 * Using `300` as power-select uses the same time duration
		 */
		if (filteredOptions.length) {
			later(
				'afterRender',
				() => {
					this.select.actions.highlight(filteredOptions[0]);
				},
				300
			);
		}
		return filteredOptions;
	}),

	/**
	 * Overwriting this method of power-select/options component.js as by default that method gets
	 * the object from the options array. But our case, we need to get the index object from
	 * filteredOptions
	 *
	 * @param { int } index
	 * @returns Option
	 */
	_optionFromIndex(index) {
		let parts = index.split('.');
		let options = this.filteredOptions;
		let option = options[parseInt(parts[0], 10)];
		for (let i = 1; i < parts.length; i++) {
			option = option.options[parseInt(parts[i], 10)];
		}
		return option;
	},
});
