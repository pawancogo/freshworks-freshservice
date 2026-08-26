import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class AssociationsDropDownComponent extends Component {
	@tracked config;
	@tracked showModal = false;

	@action
	showAssociateSideModal(config, disabled, dropdown) {
		if(disabled) return;

		// merge both configs and send below
		this.config = { ...this.args.config, ...config };
		this.showModal = true;
	}

	@action
	disableOption(config) {
		if(config.multiple) return false;

		return this.args.config.associatedModulesList.includes(config.subModuleType || config.subModuleName);
	}
}