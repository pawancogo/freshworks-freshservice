import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";

import { action, set } from '@ember/object';
import { task, timeout } from 'ember-concurrency';

export default class UIRuleAttributesFieldsOptionsComponent extends Component {

	@tracked showKeyField = true;

	@tracked showInputElement = false;

	@tracked searchTerm = '';

	@tracked focusedOptionIndex = -1;

	@tracked focusedOptionGroup = Object.keys(this.filteredkeyChoices || {})[0] || '';

	dropdown = null;
	inputElement =  null;
	horizontalPositionDropdown = 'auto';
	verticalPositionDropdown = 'auto';
	showValueField = true;

	get argsKeyChoices() {
		return this.args.keyChoices || [];
	}

	get argsSelectedChoice() {
		return this.args.selectedChoice || [];
	}

	get isToShowInputElement(){
		return !this.args.isParentDropdownOpen  && (this.argsSelectedChoice.length === 0 || this.showInputElement);
	}

	get showSelectedChoice() {
		return !this.args.isParentDropdownOpen && !this.args.hideParentSelected && this.showKeyField;
	}

	get filteredkeyChoices() {
		let keyChoices = this.argsKeyChoices;
		if(this.searchTerm) {
			keyChoices = this.argsKeyChoices.filter((ele) => {
				return this.fuzzySearch(ele.text, this.searchTerm);
			});
		}
		// Groupby group key
		keyChoices = keyChoices.reduce(function(acc, ele) {
			(acc[ele['group']] = acc[ele['group']] || []).push(ele);
			return acc;
		}, {});
		return keyChoices;
	}

	fuzzySearch(fullText, searchTerm){
		let fullTextLC = fullText.toLowerCase(), startFromIndex = -1;
		searchTerm = searchTerm.toLowerCase();
		for (let i=0; i < searchTerm.length ; i++){
			let searchChar = searchTerm[i];
			if (!~(startFromIndex = fullTextLC.indexOf(searchChar, startFromIndex + 1)))
				return false;
		}
		return true;
	}

	@(task(function*(value) {
		yield timeout(350);
		this.searchTerm = value;
	}).restartable()) onSearchInput;

	setElement(container, args){
		let thisComponent = args[0];
		let elementName = args[1];
		set(thisComponent, elementName, container);
		if(elementName === 'inputElement' && thisComponent.args.initiallyOpened) {
			thisComponent.inputElement.focus();
		}
		// needed for condition dropdown value to be changed based on selected key
		if(thisComponent.isToShowInputElement && thisComponent.args.initiallyOpened && thisComponent.args.onDropDownOpen) {
			thisComponent.args.onDropDownOpen();
		}
	}

	onUpdateChoice(updatedChoice){
		if(this.args.onUpdateChoice) {
			if(updatedChoice[0]){
				this.args.onUpdateChoice(updatedChoice[0].value);
			} else {
				this.args.onUpdateChoice('')
			}
		}
	}

	@action
	registerAPIBasicDropDown(dropdown){
		dropdown && set(this, 'dropdown', dropdown);
	}

	@action
	onDropDownChoiceClick(dropdown, ele, event) {
		this.onUpdateChoice([ele]);
		this.closeDropdown(dropdown, event);
	}

	@action
	onEditChoice() {
		if(this.args.showParentFieldOptions) {
			this.args.showParentFieldOptions();
			return;
		}
		if(this.argsKeyChoices.length > 0){
			this.dropdown.actions.open();
		}
	}

	@action
	onInputFocus() {
		this.dropdown.actions.open();
	}

	@action
	handleKeyDown(dropdown, event) {
		const { key } = event;
		const choices = this.filteredkeyChoices || {};

		if (!choices || Object.keys(choices).length === 0) {
			return;
		}

		let focusedIndex = this.focusedOptionIndex || 0;
		let focusedGroup = this.focusedOptionGroup || Object.keys(choices)[0];
		let focusUpdated = false;

		const groupKeys = Object.keys(choices); // Group keys ["1", "2", "4"]
		// Ensure focusedGroup is a valid group in choices
		if (!groupKeys.includes(focusedGroup)) {
			focusedGroup = groupKeys[0]; // Default to the first group if current group is invalid
		}

		// To find the index of the current group in groupKeys
		const currentGroupIndex = groupKeys.indexOf(String(focusedGroup));
		const currentGroupChoices = choices[focusedGroup] || [];

		switch (key) {
			case 'ArrowDown':
				event.preventDefault(); // prevents the page from scrolling / Move

				if (focusedIndex < currentGroupChoices.length - 1) {
					// Move focus within the current group
					focusedIndex += 1;
					focusUpdated = true;
				} else if (currentGroupIndex < groupKeys.length - 1) {
					// Move to the next group if any
					focusedGroup = groupKeys[currentGroupIndex + 1];
					focusedIndex = 0;
					focusUpdated = true;
				}
				break;
			case 'ArrowUp':
				event.preventDefault();
				if (focusedIndex > 0) {
					focusedIndex -= 1;
					focusUpdated = true;
				} else if (currentGroupIndex > 0) {
					focusedGroup = groupKeys[currentGroupIndex - 1];
					focusedIndex = choices[focusedGroup].length - 1;
					focusUpdated = true;
				}
				break;
			case 'Enter':
				if (focusedIndex >= 0) {
					event.preventDefault();
					const focusedChoice = currentGroupChoices[focusedIndex];
					this.onDropDownChoiceClick(dropdown, focusedChoice, event);
				}
				break;
			case 'Escape':
			case 'Tab':
				this.closeDropdown(dropdown, event);
				break;
			default:
				break;
		}

		if (focusUpdated) {
			//To reduce unnecessary DOM updates
			if (focusedGroup !== this.focusedOptionGroup || focusedIndex !== this.focusedOptionIndex) {
				this.setFocusedOption(focusedGroup, focusedIndex);
				this.scrollToFocusedOption();
			}
		}
	}

	@action
	closeDropdown(dropdown, event) {
		if (dropdown.isOpen) {
			dropdown.actions.close(dropdown, event);
		}
	}

	//Ensure the focused option is in view
	@action
	scrollToFocusedOption() {
		// Find the element of the focused option by its index and group id
		const focusedOption = document.querySelector(`
			[data-option-index="${this.focusedOptionIndex}"][data-group-id="${this.focusedOptionGroup}"]`
		);

		if (focusedOption) {
			focusedOption.scrollIntoView({
				behavior: 'smooth',
				block: 'nearest'
			});
		}
	}

	@action
	setFocusedOption(group, index) {
		this.focusedOptionIndex = index;
		this.focusedOptionGroup = group;
	}

	@action
	onChoiceMouseEnter(group, index) {
		this.setFocusedOption(group, index);
	}

	@action
	onChoiceMouseLeave() {
		this.setFocusedOption(this.focusedOptionGroup, -1);
	}

	@action
	onDropDownOpen(){
		this.args.onDropDownOpen();
		this._toggleInputElementVisibility(true);
	}

	@action
	onDropDownClose(dd, e) {
		this.args.onDropDownClose();

		if (this.args.closeDropdownAfterSelect) {
			if((this.argsKeyChoices?.length > 0) && e?.target?.id !== this.inputElement?.id) {
				this._toggleInputElementVisibility(false);
				this.searchTerm = '';
				this.inputElement.value = '';
			}
			return true;
		}

		if(!e){
			return false;
		} else {
			if((this.argsKeyChoices?.length > 0) && e.target?.id !== this.inputElement?.id) {
				this._toggleInputElementVisibility(false);
			}
			return true;
		}
	}

	_toggleInputElementVisibility(showInput) {
		this.showKeyField = !showInput;
		this.showInputElement = showInput;

		//Focus on the input element when it is shown.
		if (showInput) {
			requestAnimationFrame(() => {
			this.inputElement?.focus();
			});
		}
	}


	@action
	calculatePosition($trigger, $dropdown, nullObj, position) {
		//TODO: Calc the this.verticalPositionDropdown
		return position;
	}

}
