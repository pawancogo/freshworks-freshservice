import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { later } from '@ember/runloop'
import { action, set } from '@ember/object';

export default class UIRuleAttributesFieldsComponent extends Component {

	@tracked isContainerFocus = false;
	@tracked hideParentSelected = !this.args.selectedParentField;

	element = null;
	showValueField = true;

	get isParentDropdownOpen() {
		return this.hideParentSelected || this.parentFieldDropdown.isOpen || !this.args.selectedParentField;
	}

	setElement(container, args){
		let thisComponent = args[0];
		let elementName = args[1];
		set(thisComponent, elementName, container);
	}

	@action
	onParentFieldDropdownToggle() {
		this.hideParentSelected = !this.hideParentSelected;
	}

	@action
	onKeyDropDownOpen() {
		this.isContainerFocus = true;
	}

	@action
	onKeyDropDownClose() {
		this.isContainerFocus = false;
	}

	@action
	onConditionDropDownOpen() {
		this.isContainerFocus = true;
		if(this.args.onConditionDropDownOpen) {
			this.args.onConditionDropDownOpen(this.args.selectedKeyChoice);
		}
	}

	@action
	onConditionDropDownClose() {
		this.isContainerFocus = false;
	}

	@action
	onContainerFocusIn() {
		this.isContainerFocus = true;
	}

	@action
	onContainerFocusout() {
		later(() => {
			this.isContainerFocus = false;
		}, 0);
	}

	@action
	registerAPIParentFieldBasicDropDown(dropdown){
		dropdown && set(this, 'parentFieldDropdown', dropdown);
	}

	@action
	showParentFieldOptions() {
		this.parentFieldDropdown.actions.open();
		this.hideParentSelected = true;
	}

	@action
	backToParentFieldOptions(choiceDropdown, evt) {
		if(choiceDropdown.isOpen) {
			choiceDropdown.actions.close(choiceDropdown, evt);
		}
		this.hideParentSelected = true;
		this.parentFieldDropdown.actions.open();
	}
}
