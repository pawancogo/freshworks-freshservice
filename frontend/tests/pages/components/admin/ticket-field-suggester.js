import { create, isVisible, clickable, text, attribute, collection } from 'ember-cli-page-object';

export default create({
	configureFieldsButton: {
		scope: '[data-test-id="configure-fields-btn"]',
		isVisible: isVisible(),
		click: clickable()
	},
	settingsLink: {
		scope: '.field-suggester-settings',
		isVisible: isVisible()
	},
	configSlider: {
		scope: '.tfs-config-slider',
		isVisible: isVisible()
	},
	modalCloseButton: {
		scope: '[data-test-id="ember-modal-close"]',
		click: clickable()
	},
	enabledTab: {
		scope: '[data-test-id="enabled-config-pane-tab"]',
		countText: text('span[data-count]'),
		countAttribute: attribute('data-count', 'span[data-count]'),
	},
	disabledTab: {
		scope: '[data-test-id="disabled-config-pane-tab"]',
		countText: text('span[data-count]'),
		countAttribute: attribute('data-count', 'span[data-count]'),
		click: clickable(),
	},
	enabledFields: collection('#enabled-config-pane .fields-container', {
    toggleSwitchChecked: {
      scope: 'label .checked',
			isVisible: isVisible()
    },
    toggleSwitchUnchecked: {
      scope: 'label .unchecked',
			isVisible: isVisible()
    },
    toggleSwitch: {
      scope: 'input',
      click: clickable()
    }
  }),
	disabledFields: collection('#disabled-config-pane .fields-container', {
    toggleSwitchChecked: {
      scope: 'label .checked',
			isVisible: isVisible()
    },
    toggleSwitchUnchecked: {
      scope: 'label .unchecked',
			isVisible: isVisible()
    },
    toggleSwitch: {
      scope: 'input',
      click: clickable()
    }
  }),
	tabsContainer: {
		isVisible: isVisible('.tfs-config-tabs'),
	},
	enabledEmptyState: {
		isVisible: isVisible('.empty-states'),
	},
	errorAlert: {
		scope: '.tfs-error-alert',
		isVisible: isVisible(),
	},
	disabledCustomFieldInput: {
		scope: '#disabled-config-pane .tfs-config-custom-field input',
		isDisabled: attribute('disabled')
	},
});
