import {
	create, isVisible, clickable, text, hasClass, fillable, collection
} from 'ember-cli-page-object';

const SELECTORS = {
    USERS_CHANNEL_CONFIG_MODAL: '.users-channel-config-modal',
    TEST_USERS: '[data-test-field-name="selectUsersForYourTestGroup"]',
    CHANNEL_FIELDS: '[data-test-id="channel-fields-wrapper"]',
    SUBMIT_BUTTON: '[data-test-id="modal-submit"]',
    CANCEL_BUTTON: '[data-test-id="modal-cancel"]',
    CHANNEL_NAME_INPUT: '[data-test-id="channel-name-input"]',
    TEAMS_DROPDOWN: '[data-test-id="select-team-field"] .ember-basic-dropdown-trigger'
}

export default create({
    configModal: {
        scope: SELECTORS.USERS_CHANNEL_CONFIG_MODAL,
        isVisible: isVisible(),
        header: {
            title: text('.ember-modal-header #modal-title')
        },
        submitButton: {
            scope: SELECTORS.SUBMIT_BUTTON,
            text: text(),
            click: clickable(),
            isDisabled: hasClass('disabled') 
        },
        cancelButton: {
            scope: SELECTORS.CANCEL_BUTTON,
            click: clickable()
        },
        usersDropdown: {
            scope: SELECTORS.TEST_USERS,
            isVisible: isVisible()
        }
    },
		
		usersField: {
			dropdownTrigger: '[data-test-field-name="selectUsersForYourTestGroup"] .ember-basic-dropdown',
			value: collection('[data-test-field-name="selectUsersForYourTestGroup"] .ember-power-select-multiple-options li', {
				removeBtn: {
					scope: '.ember-power-select-multiple-remove-btn'
				}
			})
		},

    channelFields: {
        scope: SELECTORS.CHANNEL_FIELDS,
        isVisible: isVisible(),
        channelName: {
            scope: SELECTORS.CHANNEL_NAME_INPUT,
            isVisible: isVisible(),
            fillIn: fillable()
        },
        teams: {
            dropdown: SELECTORS.TEAMS_DROPDOWN,
            isVisible: isVisible()
        },
        teamErrorMessage: { 
            scope: '[data-test-id="team-error-message"]',
            isVisible: isVisible(),
            text: text()
         },
        channelErrorMessage: {
            scope: '[data-test-id="channel-error-message"]',
            isVisible: isVisible()
        }
    }
})