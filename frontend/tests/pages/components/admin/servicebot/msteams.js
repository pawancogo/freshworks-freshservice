import {
  create, isVisible, clickable, property, text, collection, attribute
} from 'ember-cli-page-object';

const SELECTORS = {
	'HOW_TO_INSTALL': '[data-test-id="how-to-install-container"]',
	'ADD_CHANNELS': '[data-test-id="add-channels"]',
	'ADD_CHANNELS_BTN': '[data-test-id="add-channels-btn"]',
	'NOTIFICATION_CONFIGS': '[data-test-id="notfication-configs"]',
	'CONFIGS_TITLE': '[data-test-id="configs-title"]',
	'CHECKBOX_CONTAINER': '[data-test-id="checkbox-container"]',
	'CHECKBOX_INPUT': '[data-test-id="checkbox-input"]',
	'CHECKBOX_LABEL': '[data-test-id="checkbox-label"]',
	'HOW_TO_INSTALL_TAB': '#tab_how_to_install'
}

export default create({
	installPage:{
		isHowToInstallTabVisible: isVisible(SELECTORS.HOW_TO_INSTALL),
		clickHowToInstallTab: clickable(SELECTORS.HOW_TO_INSTALL_TAB)
	},
	settingsPage: {
		addChannels:{
			scope: SELECTORS.ADD_CHANNELS,
			button: {
				scope: SELECTORS.ADD_CHANNELS_BTN,
				click: clickable(),
				isDisabled: property('disabled'),
				hover: ()=>{
					const element = document.querySelector(SELECTORS.ADD_CHANNELS);
					const event = new MouseEvent('mouseenter', { bubbles: true, cancelable: true });
					element.dispatchEvent(event);
				}
			}
		},
		notificationConfigsList: collection(SELECTORS.NOTIFICATION_CONFIGS, {
			title: text(SELECTORS.CONFIGS_TITLE),
			configsList: collection(SELECTORS.CHECKBOX_CONTAINER, {
				input: {
					scope: SELECTORS.CHECKBOX_INPUT,
					name: attribute('id'),
					isChecked: property('checked'),
					click: clickable()
				},
				title: text(SELECTORS.CHECKBOX_LABEL)
			})
		})
	}
});
