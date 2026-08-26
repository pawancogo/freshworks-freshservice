/**
 * This is same as multi select field but the groups are rendered as tabs
 * This component provides
 * Search and selecting multiple options from the passed options
 *
 * Usage: Provide a schema like below for DynamicFormFor field
 * {
    name: 'notify',
    label: 'fs.common.notify_field',
    inputType: 'render-component',
		optionLabelPath: 'nameWithType',
		placeholder: 'fs.common.notify_field_search_text',
		required: true,
		editable: true,
		disabled: false,
		fieldClasses: 'active'
		labelClasses: 'hide'
		autocomplete: 'off',
		onOptionChange = this.onUpdateValue
		search: this.search
    fieldOptions: {
      componentPath: 'ui-components/multi-select-groups-as-tabs',
    }
  }
	
	It can be used as a standalone component as well 
	
	<UiComponents::MultiSelectGroupsAsTabs
		@options={{this.initialOptions}}
		@onOptionChange = {{this.onUpdateValue}}
		@object = {{this}}
		@search = {{this.onSearch}}
		@propertyName = "responders"
		@optionLabelPath = "nameWithType"
		@placeholder = {{t "fs.tickets.oncall_details.add_responders_placeholder" }}
		@labelClasses = "hide"
	/>
 */

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';

export default class MultiSelectGroupsAsTabsComponent extends Component {

	@tracked currentActiveTab;
	@tracked tabs;

	constructor() {
		super(...arguments);
		['options', 'fieldActions', 'disabled', 'required', 'optionLabelPath', 
		'labelClasses', 'placeholder', 'fieldClasses', 'classNames', 'showHint', 'hintMessage'].forEach(prop => {
			Object.defineProperty(this, prop, {
				get() {
					return this.getSchemaOrArgsValue(prop);
				}
			});
		});
		assert(
			'Options is required to show tabs',
			isPresent(this.options)
		);
		this.setTabs();
		this.setInitialActiveTab();
	}
	
	getSchemaOrArgsValue(key) {
		return this.args.schema?.[key] || this.args?.[key];
	}

	setTabs() {
		this.tabs = this.options ? this.options.map((tab) => {
			return {
				...tab,
				label: tab.groupName,
			};
		}) : [];
	}

	setInitialActiveTab() {
		this.currentActiveTab = this.options[0]?.id;
	}

	/**
	 * This will set the current tab with the tab passed
	 * After tab is set, the focus will be set to the input box and 
	 * the list of options will be scrolled to the top
	 * @param {*} tab 
	 */
	@action
	onTabChange(tab) {
		this.currentActiveTab = tab;
		const inputElement = document.querySelector('.ember-power-select-trigger-multiple-input');
		inputElement?.focus();
		const powerSelectElement = document.querySelector('.ember-power-select-multiple-list');
		if (powerSelectElement) {
			powerSelectElement.scrollTop = 0;
		}
	}
	
	@action
	onOptionChange(model, property, value) {
		if(this.args.onOptionChange) {
			this.args.onOptionChange(model, property, value);
		} else {
			set(model, property, value);
		}
	}

	@action
	onClose() {
		this.setInitialActiveTab();
	}
}
