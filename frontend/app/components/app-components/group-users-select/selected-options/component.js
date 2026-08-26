import Component from '@glimmer/component';
import { action } from '@ember/object';

import { isValidNotifyItem } from 'freshservice/utils/collab-widget';
import {
	CUSTOM_EMAIL_TYPE, OPTION_LABEL_PATH
} from 'freshservice/constants/common/groups-users-field';
export default class EditorFieldSelectedOptionComponent extends Component {
	customEmailType = CUSTOM_EMAIL_TYPE;
	optionLabelPath = OPTION_LABEL_PATH;

	/**
	 * Returns the primary and secondary data to be displayed based on the option type
	 * If option is a model
	 * 	- we have primary label as name
	 * 	- secondary label based on modelName
	 * If option is a custom email type, we show option's `optionLabelPath` value
	 */
	get displayLabels(){
		let option = this.args.option,
			modelName = option?.constructor?.modelName,
			displayLabels = {};

		if(modelName && ['group', 'agent', 'requester'].includes(modelName)) {
			const modelSecLabelMap = {
				agent: ['email'],
				requester: ['primaryEmail', 'email']
			}
			let modelSecLabelKey = modelSecLabelMap[modelName]?.find((modelSecLabelKey) => !!option[modelSecLabelKey]);
			displayLabels = {
				primary: option.name,
				secondary: modelSecLabelKey ? option[modelSecLabelKey] : null
			}
		} else if (option.type === this.customEmailType){
			displayLabels.primary = option[this.optionLabelPath]
		}

		return displayLabels
	}

	@action
	onDidInsert(element) {
		let option = this.args.option;
		if(!isValidNotifyItem(option)) {
			element.parentElement.classList.add('ember-power-select-multiple-option-error');
		}
	}
}
