import { create, clickable, fillable, isVisible, text, collection } from 'ember-cli-page-object';

export default create({

	control: {
		fieldVisible: isVisible('[data-test-field-name="workspaceId"]'),
    clickRenderComponent: clickable('[data-test-field-name="workspaceId"] .ember-power-select-trigger'),
    fillText: fillable('[data-test-field-name="workspaceId"] .ember-power-select-trigger input'),
		selectedItemText: text('[data-test-field-name="workspaceId"] .ember-power-select-trigger .ws-name'),
		emptyPlaceholder: isVisible('[data-test-field-name="workspaceId"] .ember-power-select-placeholder'),
		selectedItems: collection('[data-test-field-name="workspaceId"] .ember-power-select-multiple-options li'),
    // Find the dropdown inside the component
    dropdown: {
      scope: '[data-test-field-name="workspaceId"] .ember-power-select-options', // assuming the dropdown has a class `dropdown`
      options: collection('.ember-power-select-option', {
				name: text('.ws-name')
			}) // assuming each option has a class `dropdown-option`
    },
    // Method to select the first option in the dropdown
    selectFirstDropdownOption: clickable('[data-test-field-name="workspaceId"] .ember-power-select-option:first-child'),
    selectSecondDropdownOption: clickable('[data-test-field-name="workspaceId"] .ember-power-select-option:nth-child(2)')
	}

});
