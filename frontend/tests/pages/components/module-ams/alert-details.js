import {
	clickable,
	create,
	isVisible,
	hasClass,
	text,
	collection,
	isHidden,
	attribute,
	visitable
} from "ember-cli-page-object";

import formFields from "freshservice/tests/pages/components/utils/form-fields";

const SELECTORS = {
	BREADCRUMB_TITLE: '[data-test-id="breadcrumb-item"]',

	ALERT_SUBJECT: ".alert-details-header .subject",
	ALERT_DATE_TIME_DETAILS:
		".alert-details-header [data-test-id='date-time-details']",
	ALERT_DESCRIPTION: ".alert-details-header .description",

	ACTION_ASSOCIATE_BTN: ".bulk-action-options .associate-grp",
	ACTION_ACKNOWLEDGE_BTN: '[data-test-id="btn-acknowledge-alert"]',

	TABS: ".tabs .tabs__item",
	TAB_ALERT_LOGS:".tabs [data-test-id='alertLogs-tab']",
	TAB_ASSOCIATIONS: ".tabs [data-test-id='alertLogs-tab']",
	TAB_NOTES: ".tabs [data-test-id='notes-tab']",
	ALERT_MORE_ACTIONS:"[data-test-id='drop-down-btn-more-dots']",

	TAB_CONTENT_ALERT_LOGS: ".tabs .tabs__content #alertLogs",
	TAB_CONTENT_ASSOCIATIONS: ".tabs .tabs__content #associations",
	ALERT_LOGS_TABLE: ".alert-logs-table",
	TABLE_COLUMN_DESC_VIEW_MORE_BTN: ".cell-alert-description-item button",
	TABLE_COLUMN_MSG_VIEW_MORE_BTN: ".cell-alert-description-item .btn-link",
	TABLE_COLUMN_MSG_VIEW_LESS_BTN: ".cell-alert-description-item .btn-link",
	DESC_VIEW_MORE_BTN: "[data-test-id='description-view-more'] #line-clamp-show-more-button",
	DESC_VIEW_LESS_BTN: "[data-test-id='description-view-more'] #line-clamp-show-less-button",

	BTN_TOGGLE_PROPERTIES_SIDEBAR: "[data-test-id='btn-toggle-properties']",
	SEVERITY_BADGE: ".page-title  [data-test-id='severity-badge']",
	ALERT_LOGS_TABLE_COLUMNS:".alert-logs-table th.lt-column",
	ALERT_DESC_MODAL: ".alert-log-desc-modal",

	ALERT_PROPERTIES: {
		SELECTOR: ".alert-properties",
		TITLE: "[data-test-id='title']",
		SEVERITY_BADGE: "[data-test-id='severity-badge'] > span",
		STATUS_DROPDOWN: "[data-test-id='more-options']",
		INTEGRATION_NAME: "[data-test-id='integration-name'] > span",
		SOURCE_NAME: "[data-test-id='source-name'] > span",
		NODE_NAME: "[data-test-id='node-name'] > span",
		RESOURCE_NAME: "[data-test-id='resource'] > span",
		RESOURCE_LINK: "[data-test-id='resource'] > span > a",
		METRIC_NAME: "[data-test-id='metric-name'] > span",
		TAGS: "[data-test-id='tags'] > span",
		ACKNOWLEDGE_BY:'[data-test-id="acknowledged-by"] > span',
		RESOLVE_OPTION: '[data-test-id="resolved"]',
		SERVICE_NAME: '[data-test-id="service-name"] a',
		BUSINESS_IMPACT: '[data-test-id="business_impact"] > span',
		CPU_PERCENTAGE: '[data-test-id="cpu_percentage"] > span',
		THRESHOLD: '[data-test-id="threshold"] > span',
		NODE: '[data-test-id="node"] > span',
		CREATED_AT: '[data-test-id="created_at"] > span'
	},

	LT_SEVERITY_CELL_DETAILS: "[data-test-id='severity-cell-detail']",

	ALERT_INC_ASSOCIATION: {
		SELECTOR: ".alert-associated-incident",
		INC_ICON: ".alert-associated-incident .incident-card-icon-ticket",
		INC_DISPLAY_ID: ".alert-associated-incident .display-id",
		INC_SUBJECT: ".alert-associated-incident .subject",
		INC_PRIORITY: "[data-test-id='incident-priority']",
		INC_STATUS: "[data-test-id='incident-status']",
		INC_REQUESTER: "[data-test-id='incident-requester']",
		INC_CREATED_AT: "[data-test-id='incident-created-at']",
		INC_DUE_BY: "[data-test-id='incident-due-by']",
	},
	ALERT_ARCHIVAL_BADGE:'[data-test-id="ember-badge-warning"]',
	UNARCHIVE_BTN:"[data-test-id='btn-mark-as-unarchive']",
	ACKNOWLEDGE_BTN:"[data-test-id='btn-acknowledge-alert']",
	MODAL_CONTAINER:".ember-modal-dialog",
	MODAL_SUBMIT:"[data-test-id='modal-submit']",
	MODAL_CONTENT: '[data-test-id="rich-text-content"]',
	BUSINESS_IMPACT_VIEW_MORE_LINK: '[data-test-id="business_impact"] .btn-link'
};

export default create({
	// visit
	visit: visitable("/alerts/:id"),

	// text
	breadcrumbTitle: text(SELECTORS.BREADCRUMB_TITLE),
	alertSubjectText: text(SELECTORS.ALERT_SUBJECT),
	alertDateTimeDetailsText: text(SELECTORS.ALERT_DATE_TIME_DETAILS),
	alertDescriptionText: text(SELECTORS.ALERT_DESCRIPTION),
	alertPropertiesTitleText: text(SELECTORS.ALERT_PROPERTIES.TITLE),
	clickAlertPropertiesStatusDD: clickable(SELECTORS.ALERT_PROPERTIES.STATUS_DROPDOWN),
	selectResolveOption: clickable(SELECTORS.ALERT_PROPERTIES.RESOLVE_OPTION),
	alertPropertiesSeverityText: text(SELECTORS.ALERT_PROPERTIES.SEVERITY_BADGE),
	alertPropertiesIntegrationNameText: text(SELECTORS.ALERT_PROPERTIES.INTEGRATION_NAME),
	alertPropertiesSourceNameText: text(SELECTORS.ALERT_PROPERTIES.SOURCE_NAME),
	alertPropertiesNodeNameText: text(SELECTORS.ALERT_PROPERTIES.NODE_NAME),
	alertPropertiesResourceNameText: text(SELECTORS.ALERT_PROPERTIES.RESOURCE_NAME),
	alertPropertiesResourceLinkText: text(SELECTORS.ALERT_PROPERTIES.RESOURCE_LINK),
	alertPropertiesMetricNameText: text(SELECTORS.ALERT_PROPERTIES.METRIC_NAME),
	alertPropertiesTagsText: text(SELECTORS.ALERT_PROPERTIES.TAGS),
	alertPropertiesAckByText: text(SELECTORS.ALERT_PROPERTIES.ACKNOWLEDGE_BY),
	alertPropertiesServiceNameText: text(SELECTORS.ALERT_PROPERTIES.SERVICE_NAME),
	severityBadgeText: text(SELECTORS.LT_SEVERITY_CELL_DETAILS),
	associationCardText: text(SELECTORS.ALERT_INC_ASSOCIATION.SELECTOR),
	associationIncDisplayIdText: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_DISPLAY_ID),
	associationIncSubjectText: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_SUBJECT),
	associationIncPriorityext: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_PRIORITY),
	associationIncStatusText: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_STATUS),
	associationIncRequesterText: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_REQUESTER),
	associationIncCreatedAtDateText: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_CREATED_AT),
	associationIncDueByDateText: text(SELECTORS.ALERT_INC_ASSOCIATION.INC_DUE_BY),
	descriptionViewLessBtnText : text(SELECTORS.DESC_VIEW_LESS_BTN),
	msgViewMoreBtnText : text(SELECTORS.TABLE_COLUMN_MSG_VIEW_MORE_BTN),
	archivedBadgeContent:text(SELECTORS.ALERT_ARCHIVAL_BADGE),
	alertPropertyBusinessImpactText: text(SELECTORS.ALERT_PROPERTIES.BUSINESS_IMPACT),
	alertPropertyCpuPercentageText: text(SELECTORS.ALERT_PROPERTIES.CPU_PERCENTAGE),
	alertPropertyThresholdText: text(SELECTORS.ALERT_PROPERTIES.THRESHOLD),
	alertPropertyNodeText: text(SELECTORS.ALERT_PROPERTIES.NODE),
	modalContentText: text(SELECTORS.MODAL_CONTENT),
	alertPropertyCreatedAtText: text(SELECTORS.ALERT_PROPERTIES.CREATED_AT),

	// hasClass
	isAssociateBtnDisabled: hasClass("disabled", SELECTORS.ACTION_ASSOCIATE_BTN),

	// hidden
	isAssociateBtnNotVisible: isHidden(SELECTORS.ACTION_ASSOCIATE_BTN),

	// visible
	subjectContent: text(SELECTORS.ALERT_SUBJECT),
	isDateTimeDetailsVisible: isVisible(SELECTORS.ALERT_DATE_TIME_DETAILS),
	isDescriptionVisible: isVisible(SELECTORS.ALERT_DESCRIPTION),
	isAssociationBtnVisible: isVisible(SELECTORS.ACTION_ASSOCIATE_BTN),
	isAlertPropertiesVisible: isVisible(SELECTORS.ALERT_PROPERTIES.SELECTOR),
	isAlertLogsTableVisible: isVisible(SELECTORS.ALERT_LOGS_TABLE),
	isSeverityBadgeVisible: isVisible(SELECTORS.SEVERITY_BADGE),
	isIncidentAssociationCardVisible: isVisible(SELECTORS.ALERT_INC_ASSOCIATION.SELECTOR),
	isDescriptionViewLessBtnVisible: isVisible(SELECTORS.DESC_VIEW_LESS_BTN),
	isMsgColumnShowMoreBtnVisible: isVisible(SELECTORS.TABLE_COLUMN_MSG_VIEW_MORE_BTN),
	isDescriptionModalVisible: isVisible(SELECTORS.ALERT_DESC_MODAL),
	isBusinessImpactViewMoreLinkVisible: isVisible(SELECTORS.BUSINESS_IMPACT_VIEW_MORE_LINK),

	// collection
	tabs: collection(SELECTORS.TABS),
	alertLogsTableColumns: collection(SELECTORS.ALERT_LOGS_TABLE_COLUMNS),
	msgViewMoreBtnList: collection(SELECTORS.TABLE_COLUMN_MSG_VIEW_MORE_BTN,{
		btnText: text(),
		clickBtn:clickable()
	}),
	msgViewLessBtnList: collection(SELECTORS.TABLE_COLUMN_MSG_VIEW_LESS_BTN,{
		btnText: text(),
		clickBtn:clickable()
	}),

	// hasClass
	isAlertLogsTabActive: hasClass("active", SELECTORS.TAB_ALERT_LOGS),
	isToggleButtonActive: hasClass(
		"active",
		SELECTORS.BTN_TOGGLE_PROPERTIES_SIDEBAR
	),
	isResourceLink: hasClass("btn-link", SELECTORS.ALERT_PROPERTIES.RESOURCE_LINK),

	// attributes
	severityBadgeClassNames : attribute('class', SELECTORS.LT_SEVERITY_CELL_DETAILS),

	// clickables
	togglePropertiesSidepane: clickable(SELECTORS.BTN_TOGGLE_PROPERTIES_SIDEBAR),
	clickDescriptionViewLessBtn: clickable(SELECTORS.DESC_VIEW_LESS_BTN),
	clickAssociationsTab: clickable(SELECTORS.TAB_ASSOCIATIONS),
	clickLogsTab: clickable(SELECTORS.TAB_ALERT_LOGS),
	clickEmailTableDescColumn: clickable(SELECTORS.TABLE_COLUMN_DESC_VIEW_MORE_BTN),
	clickBusinessImpactViewMoreLink: clickable(SELECTORS.BUSINESS_IMPACT_VIEW_MORE_LINK),

	unarchiveAlertBtn:{
		scope:SELECTORS.UNARCHIVE_BTN
	},
	acknowledgeAlertBtn:{
		scope:SELECTORS.ACKNOWLEDGE_BTN
	},
	unarchivalModalContainer:{
		scope:SELECTORS.MODAL_CONTAINER
	},
	restoreAlertBtn:{
		scope:SELECTORS.MODAL_SUBMIT
	},
	archivalBadge:{
		scope:SELECTORS.ALERT_ARCHIVAL_BADGE
	},
	moreActions:{
		scope:SELECTORS.ALERT_MORE_ACTIONS
	},
	// form fields
	formUtils: formFields,
	acknowledgeBtn:{
		scope:SELECTORS.ACTION_ACKNOWLEDGE_BTN,
		isDisabled: hasClass('disabled')
	},
	descriptionViewMoreBtn: {
		scope:SELECTORS.DESC_VIEW_MORE_BTN
	},
	tabNotes:{
		scope:SELECTORS.TAB_NOTES,
		isActive:hasClass('active')
	},

	//attributes
	resourceNameLink: attribute('href', SELECTORS.ALERT_PROPERTIES.RESOURCE_LINK),
});
