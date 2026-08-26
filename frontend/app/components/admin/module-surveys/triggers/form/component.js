import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { FORM_TABS, TAB_INDEX_MAP, FORM_COMPONENT_PREFIX } from 'freshservice/constants/triggers/form';
import { inject as service } from '@ember/service';
export default class ModuleTriggerFormComponent extends Component {
	formTabs = FORM_TABS;
	componentPrefix = FORM_COMPONENT_PREFIX;

	@service currentAccount;

	@tracked toggleTriggerModal = true;
	@tracked activeTabIndex = 0;
	@tracked lastCompleteTabIndex;
	@tracked showUnsavedPopup = false;
	@tracked channelTabRendered = false;
	@tracked setTriggerModalReadOnly = false;

	get isTriggerEditable() {
		return this.args.triggerEditable && !this.setTriggerModalReadOnly;
	}

	@action
	getPaneItemClass(tabName) {
		let tabIndex = TAB_INDEX_MAP[tabName];

		if (this.lastCompleteTabIndex == null || this.lastCompleteTabIndex < tabIndex) {
			return '';
		}

		return 'filled'
	} 

	@action
	disableTab(index) {
		let hasLastCompleteTab = this.lastCompleteTabIndex || this.lastCompleteTabIndex === 0;
		if (hasLastCompleteTab) {
			return index > this.lastCompleteTabIndex + 1 && index > this.activeTabIndex;
		}

		return true;
	}

	@action
	goToNextTab() {
		if (this.lastCompleteTabIndex == null || this.lastCompleteTabIndex < this.activeTabIndex) {
			this.lastCompleteTabIndex = this.activeTabIndex;
		}

		this.activeTabIndex += 1;

		// The model's dirty state isn't triggered when editing channel content within an iframe  
		// Therefore, we manually set the model to dirty when accessing the channels tab to show confirmation popup
		if (this.activeTabIndex === 2) {
			this.channelTabRendered = true;
		}
	}

	@action
	goToPreviousTab() {
		this.activeTabIndex -= 1;
		this.lastCompleteTabIndex -= 1;  
	}

	@action
	handleOnTriggerModalClose() {
		const hasChangedAttributes = this.args.model && Object.keys(this.args.model.changedAttributes()).length > 0;
		if (this.isTriggerEditable && (hasChangedAttributes || this.channelTabRendered)) {
			this.showUnsavedPopup = true;
			this.toggleTriggerModal = true;
		} else {
			this.args.onModelClose?.();
			this.toggleTriggerModal = false;
		}
	}

	@action
	handleUnsavedDialogCancel() {
		this.showUnsavedPopup = false;
	}

	@action
	handleUnsavedDialogProceed() {
		this.args.onModelClose?.();
		this.showUnsavedPopup = false;
		this.toggleTriggerModal = false;
	}

	@action
	updateTriggerModalState(state) {
		this.setTriggerModalReadOnly = state;
	}

}