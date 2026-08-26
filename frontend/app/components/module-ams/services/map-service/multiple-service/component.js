import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { run } from '@ember/runloop';
import { alias } from 'macro-decorators';
import { URLS } from 'freshservice/constants/app-constants';
import { validateRegex } from 'freshservice/utils/common';

export default class ModuleAmsMapServiceMultipleService extends Component {
	rubularLink = URLS.RUBULAR_LINK;

	@tracked payloadValue = this.args.payloadValue;
	@tracked regexValue = this.args.regexValue;
	@tracked multipleError = this.args.multipleError;
	@tracked showFieldMappingModal = false;

	@alias('args.integration.assetMappingSettings') assetMappings;

	get isInvalid() {
		return ((this.assetMappings?.source || undefined) == this.payloadValue[0] && (this.assetMappings?.regex || '') == this.regexValue);
	}

  get showAddButton() {
		return this.payloadValue.length === 0;
	}

  @action
	onAttributeDelete() {
		this.payloadValue = [];
    this.args.updatePayload(this.payloadValue);
	}

	@action
	openLabelsModal() {
		// Show modal for current row
		this.showFieldMappingModal = true;

		// Auto scroll to keep modal within view
		run.later(() => {
			let modal = document.querySelector(`.field-label-selector-payload`);
			modal && modal.scrollIntoView({ behavior: 'smooth', block: 'center', inline: 'nearest' });
		}, 100);
	}

	@action
	closeLabelsModal() {
		this.showFieldMappingModal = false;
	}

	@action
	onLabelSelected(selectedLabel) {
		this.payloadValue = [selectedLabel];
    this.args.updatePayload(this.payloadValue);
		this.showFieldMappingModal = false;
		if(this.multipleError.payload) {
			set(this.multipleError, 'payload', false);
		}
	}

	@action
	updateRegexVal() {
		if(this.multipleError.regex) {
			set(this.multipleError, 'regex', !validateRegex(this.regexValue));
		}
    this.args.updateRegex(this.regexValue);
	}
}