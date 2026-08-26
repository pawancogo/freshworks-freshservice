import {
	create,
	isVisible,
	collection,
	clickable,
	attribute,
	property,
	text
} from 'ember-cli-page-object';

const SELECTORS = {
	FEATURE_ICON: '[data-test-id="feature-icon"]',
	APP_NAME: '[data-test-id="app-title"]',
	APP_DESCRIPTION: '[data-test-id="app-description"]',
	SUB_CONFIG_CARD: '[data-test-id$="-subconfig-card"]',
	CONFIG_TOGGLE_STATE:
		'[data-test-id="config-state-toggle"] [data-test-checkbox]',
	CONFIG_TOGGLE_STATE_WRAPPER:
		'[data-test-id="config-state-toggle-wrapper"]',
	SUB_CONFIG_TOGGLE_STATE:
		'[data-test-id="submodule-state-toggle"] [data-test-checkbox]',
	PLAN_TAG: '[data-test-id="plan-tag"]',
	SETTINGS_BUTTON: '[data-test-id="app-settings-button"]',
	DELETE_BUTTON: '[data-test-id="app-delete-button"]',
	CONFIG_LIST: '[data-test-id="feature-list"]',
	CONFIG_CARD: '[data-test-id$="-config-card"]',
	AUTHORIZE_BANNER: '[data-test-id="reauth-banner"]',
	AUTHORIZE_BUTTON: '[data-test-id="authorize-button"]',
	DELETE_CONFIRMATION_POPUP: '.uninstall-modal [data-test-id="ui-modal-body"]',
	CONFIRM_UNINSTALL_BUTTON: '.uninstall-modal [data-test-id="modal-submit"]',
	CANCEL_UNINSTALL_BUTTON: '.uninstall-modal [data-test-id="modal-cancel"]',
	TEAMS_UPGRADE_BTN: '.teams-upgrade-content',
	GET_STARTED_BUTTON: '[data-test-id="user-get-started-button"]',
	EDIT_USERS_BUTTON: '[data-test-id="edit-users-button"]',
	CREATE_CHANNEL_BUTTON: '[data-test-id="create-channel-button"]',
	LEARN_MORE: '[data-test-id="learn-more"]',
	CONFIG_CARD_DESCRIPTION: '.config-description'
};

export default create({
	header: {
		appName: text(SELECTORS.APP_NAME),
		appDescription: text(SELECTORS.APP_DESCRIPTION),
		deleteBtn: {
			scope: SELECTORS.DELETE_BUTTON,
			isVisible: isVisible(),
			click: clickable()
		},
		settingsBtn: {
			scope: SELECTORS.SETTINGS_BUTTON,
			isVisible: isVisible(),
			click: clickable()
		},
		deleteConfirmationPopup: {
			scope: SELECTORS.DELETE_CONFIRMATION_POPUP,
			isVisible: isVisible()
		},
		cancelUninstallButton: {
			scope: SELECTORS.CANCEL_UNINSTALL_BUTTON,
			click: clickable()
		},
		confirmButton: {
			scope: SELECTORS.CONFIRM_UNINSTALL_BUTTON,
			isVisible: isVisible(),
			click: clickable()
		},
		authorizeBanner: {
			scope: SELECTORS.AUTHORIZE_BANNER,
			isVisible: isVisible(),
			authorizeButton: {
				scope: SELECTORS.AUTHORIZE_BUTTON,
				isVisible: isVisible()
			}
		},
		upgradeBtnVisible: isVisible(SELECTORS.TEAMS_UPGRADE_BTN)
	},
	featureList: {
		scope: SELECTORS.ENABLE_FEATURES_MODAL,
		isVisible: isVisible(),
		configs: collection(SELECTORS.CONFIG_CARD, {
			name: attribute('data-test-id'),
			workspaceId: attribute('data-test-workspace-id'),
			toggleBtn: {
				scope: SELECTORS.CONFIG_TOGGLE_STATE,
				isVisible: isVisible(),
				isToggledOn: property('checked'),
				click: clickable(),
				isDisabled: property('disabled', this),
				hover: () => {
					const element = document.querySelector(SELECTORS.CONFIG_TOGGLE_STATE_WRAPPER);
					const event = new MouseEvent('mouseenter', {
						bubbles: true,
						cancelable: true
					});
					element.dispatchEvent(event);
				}
			},
			description: {
				scope: SELECTORS.CONFIG_CARD_DESCRIPTION,
				text: text()
			},
			featureIcon: {
				scope: SELECTORS.FEATURE_ICON,
				isVisible: isVisible()
			},
			planTag: {
				scope: SELECTORS.PLAN_TAG,
				isVisible: isVisible()
			},
			subConfig: {
				scope: SELECTORS.SUB_CONFIG_CARD,
				isVisible: isVisible(),
				toggleBtn: {
					scope: SELECTORS.SUB_CONFIG_TOGGLE_STATE,
					isVisible: isVisible(),
					isToggledOn: property('checked'),
					click: clickable(),
					isDisabled: property('disabled')
				}
			},
			downgradeCard: {
				scope: '[data-test-id="feature-downgrade-card"]',
				isVisible: isVisible()
			},
			upgradeCard: {
				scope: '[data-test-id="feature-upgrade-card"]',
				isVisible: isVisible()
			},
			submitButton: {
				scope: '[data-test-id="modal-submit"]',
				isVisible: isVisible(),
				click: clickable()
			},
			vaUpgradeSuccessModal: {
				scope: '[data-test-id="va-upgrade-success-modal"]',
				isVisible: isVisible()
			},
			upgradeButton: {
				scope: '[data-test-id="feature-upgrade-button"]',
				click: clickable()
			}
		}),
		getFeatureNameFromConfigs: function(configs=this.configs){
			//Getting feature name by removing '-config-card' from the config name test id
			return configs.map(config=>config?.name.split('-config-card')[0]);
		},
		getWorkspaceFeatures: function(workspaceId){
			const configs = this.configs.filterBy('workspaceId', workspaceId);
			return this.getFeatureNameFromConfigs(configs);
		},
	},
	testmode: {
		launchConfirmation: {
			scope: '.launch-everyone-confirmation-modal',
			visible: isVisible(),
			confirm: clickable('[data-test-id="modal-submit"]'),
			cancel: clickable('[data-test-id="modal-cancel"]')
		},
		notificationsSlider: {
			scope: '.notifications-modal',
			visible: isVisible()
		},
		stepperModal: {
			scope: '.stepper-modal',
			visible: isVisible()
		},
		launchall: {
			scope: '.testperiod-launchall-prompt',
			isVisible: isVisible(),
			clickLaunchForAll: clickable('.launch-everyone-button')
		},
		setupUsers: {
			scope: '.setup-user-card',
			isVisible: isVisible()
		},
		channel: {
			scope: '.testperiod-channel',
			isVisible: isVisible(),
			channelButton: {
				scope: '.testperiod-channel-button',
				text: text('.testperiod-channel-name'),
				click: clickable()
			}
		},
		usersList: {
			scope: '.testperiod-users-list',
			isVisible: isVisible(),
			card: {
				name: text('.avatar-name'),
				email: text('.avatar-email'),
				avatar: isVisible('.avatar__icon')
			}
		},
		getStarted: {
			scope: SELECTORS.GET_STARTED_BUTTON,
			click: clickable()
		},
		editUser: {
			scope: SELECTORS.EDIT_USERS_BUTTON,
			click: clickable()
		},
		createChannel: {
			scope: SELECTORS.CREATE_CHANNEL_BUTTON,
			click: clickable()
		}
	},
	learnMore: {
		scope: SELECTORS.LEARN_MORE,
		isVisible: isVisible()
	}
});
