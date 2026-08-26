import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { FREDDY_SUGGESTIONS } from 'freshservice/constants/app-components/associations/freddy-suggestions';

/**
 * FreddySuggestions Component
 *
 * This component is responsible for rendering Freddy suggestions based on the provided module name (TCPR).
 * It uses configuration from `FREDDY_SUGGESTIONS` to determine the components to render and whether they can be shown.
 */
export default class FreddySuggestions extends Component {
	@service currentAccount;
	@service currentUser;
	@service workspaces;

	/**
	 * Arguments passed to the component
	 */
	@reads('args.model') model;
	@reads('args.moduleName') moduleName;

	/**
	 * Gets the configurations for the module
	 *
	 * @returns {Array} - The configurations for the module.
	 */
	get moduleOptions() {
		return FREDDY_SUGGESTIONS[this.moduleName] || [];
	}

	/**
	 * Checks if the configuration can be shown
	 *
	 * @param {Object} moduleConfig - The configuration object.
	 * @returns {boolean} - True if the configuration can be shown, false otherwise.
	 */
	@action
	canShow(option) {
		return option.canShow.call(this);
	}

	/**
	 * Filters the association configuration based on the provided module type.
	 *
	 * @param {string} moduleType - The type of the module to filter by.
	 * @returns {Object} - The filtered entity configuration object of module.
	 */
	@action
	getModuleAssociationConfig(moduleType) {
		return this.args.associationConfig?.find(
			(config) => config.subModuleType === moduleType
		);
	}
}
