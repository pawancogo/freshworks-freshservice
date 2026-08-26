import {
	create,
	text,
  value,
  fillable,
	clickable,
	collection,
	property
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	CREATE_TITLE: ".status-pg-create-form .create-title",
	STATUS_PAGE_NAME: "[data-test-field-name='name']",
	STATUS_PAGE_URL: "[data-test-field-name='domain']",
	STATUS_PAGE_NAME_INPUT: "[data-test-field-name='name'] input",
	STATUS_PAGE_URL_INPUT: "[data-test-field-name='domain'] input",
	CREATE_STATUS_PAGE_BTN: "[data-test-id='status-page-form-submit']",
	TAB_TITLE_NAME: ".status-pg-preview-pane-wrapper .title-name",
	ALL_SERVICES: ".status-pg-preview-pane-wrapper .preview-all-services",
	TIMEZONE: ".status-pg-preview-pane-wrapper .preview-time-zone-name",
	STATUS_PAGE_TYPE: "[data-test-field-name='private'].radio-group"
}

export default create({
	createTitle					:		text(SELECTORS.CREATE_TITLE),
	statuspageNameLabel	:		text(SELECTORS.STATUS_PAGE_NAME),
	statuspageUrlLabel	:		text(SELECTORS.STATUS_PAGE_URL),
	statuspageName			:		value(SELECTORS.STATUS_PAGE_NAME_INPUT),
	statuspageUrl				:		value(SELECTORS.STATUS_PAGE_URL_INPUT),
	fillStatuspageName	:		fillable(SELECTORS.STATUS_PAGE_NAME_INPUT),
	fillStatuspageUrl		:		fillable(SELECTORS.STATUS_PAGE_URL_INPUT),
	createStatusPage		:		clickable(SELECTORS.CREATE_STATUS_PAGE_BTN),
	tabTitleName 				:		text(SELECTORS.TAB_TITLE_NAME),
	allServices 				:		text(SELECTORS.ALL_SERVICES),
	timeZone		 				:		text(SELECTORS.TIMEZONE),
	statusPageType			: {
		scope: SELECTORS.STATUS_PAGE_TYPE,
		label: {
			scope: '#form-field-radio-field-with-description.form-field--label',
		},
		options: collection("[data-test-field-name='private'].radio-field", {
			label: {
				scope: '.radio-field-with-description-label span:first-child'
			},
			description: {
				scope: '.status-page-type-option-description'
			},
			radioInput: {
				scope: '.radio-field-with-description-input',
				checked: property('checked')
			},
		}),
	}
});
