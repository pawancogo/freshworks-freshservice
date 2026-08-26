import { create, isVisible, isHidden, collection, clickable, text, property } from 'ember-cli-page-object';

const SELECTORS = {
	EMAIL_ALL_AUDIENCE: '[data-test-field-name="additionalConfig.email_all_audience"]',
	SLACK_CONFIG: '.slack-main .fields-container',
	WORKSPACE_FIELD: '[data-test-field-name="additionalConfig.slack.workspace_id"] .ember-basic-dropdown',
	SLACK_GROUPS_FIELD: '[data-test-field-name="additionalConfig.slack.channel_ids"] .ember-basic-dropdown',
	SLACK_PUBLISH_TYPE: '[data-test-field-name="additionalConfig.slack.publish_type"]',
	SLACK_PUBLISH_OPTIONS: 'input[name="announcement[additionalConfig.slack.publish_type]"]',
	DROPDOWN_TRIGGER: '.ember-basic-dropdown-trigger',
	DROPDOWN_OPTIONS: '.ember-power-select-option',
}

export default create({
  title: {
		scope: '.title',
		isVisible: isVisible()
	},
  description: {
		scope: '.description',
		isVisible: isVisible()
	},
	email: {
		scope: '#announcement-widget-channel-email',
		input: {
			scope: '[data-test-checkbox="toggle-switch-announcement-widget-channel-email"]',
		}
	},
  audienceCheckbox: {
		scope: SELECTORS.EMAIL_ALL_AUDIENCE,
		input: {
			scope: 'input[type="checkbox"]',
			checked: property('checked'),
		},
		isVisible: isVisible(),
		isHidden: isHidden()
	},
	slackConfig:{
		scope: SELECTORS.SLACK_CONFIG,
		workspaceDropdown: {
			scope: SELECTORS.WORKSPACE_FIELD,
			isVisible: isVisible(),
			click: clickable(SELECTORS.DROPDOWN_TRIGGER),
			options: collection(SELECTORS.DROPDOWN_OPTIONS, {
				text: text(),
				click: clickable()
			})
		},
		groupsDropdown: {
			scope: SELECTORS.SLACK_GROUPS_FIELD,
			isVisible: isVisible(),
			click: clickable(SELECTORS.DROPDOWN_TRIGGER),
			options: collection(SELECTORS.DROPDOWN_OPTIONS, {
				text: text(),
				click: clickable()
			})
		},
		publishType: {
			scope: SELECTORS.SLACK_PUBLISH_TYPE,
			options: collection(SELECTORS.SLACK_PUBLISH_OPTIONS, {
				isDisabled: property('disabled')
			})
		}
	},
	publishBtn: {
		scope: '.form-button--submit'
	}
});
