import {
	create,
	text,
	collection
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	ALERT_CREATE: "[data-test-id='uiComponentTimelineItem-10'] .fs-card.activity-card",
	ALERT_STATUS_CHANGE: {
		ONLY: "[data-test-id='uiComponentTimelineItem-6'] .fs-card.activity-card",
		ALERT_ACKNOWLEDGE_CHANGE: "[data-test-id='uiComponentTimelineItem-4'] .fs-card.activity-card"
	},
	ALERT_ACKNOWLEDGE_CHANGE: "[data-test-id='uiComponentTimelineItem-5'] .fs-card.activity-card",
	ALERT_INCIDENT_ASSOCIATION: "[data-test-id='uiComponentTimelineItem-8'] .fs-card.activity-card [data-test-id='item-1']",
	ALERT_NOTE_CREATE: "[data-test-id='uiComponentTimelineItem-2'] .fs-card.activity-card",
	ALERT_NOTE_UPDATE: "[data-test-id='uiComponentTimelineItem-3'] .fs-card.activity-card",
	ALERT_NOTE_DESTROY: "[data-test-id='uiComponentTimelineItem-1'] .fs-card.activity-card",
	ALERT_RULE_EXECUTION: "[data-test-id='uiComponentTimelineItem-8'] .fs-card.activity-card [data-test-id='item-0']",
	ALERT_WORKFLOW_EXECUTION_TITLE: "[data-test-id='uiComponentTimelineItem-9'] .fs-card.activity-card.workflow-list .list-title",
	ALERT_WORKFLOW_EXECUTION_LIST: "[data-test-id='uiComponentTimelineItem-9'] .fs-card.activity-card.workflow-list .list-items li",
	WEBREQUEST: "[data-test-id='uiComponentTimelineItem-9'] .fs-card.activity-card.workflow-list .list-items li[data-test-id='item-5']",
	TIMER: "[data-test-id='uiComponentTimelineItem-9'] .fs-card.activity-card.workflow-list .list-items li[data-test-id='item-6']",
	ALERT_SUPPRESSED_EVENT: "[data-test-id='uiComponentTimelineItem-9'] .fs-card.activity-card.workflow-list .list-items li[data-test-id='item-9']",
	WAITING_EVENT: "[data-test-id='uiComponentTimelineItem-9'] .fs-card.activity-card.workflow-list .list-items li[data-test-id='item-10']",
	ALERT_SUPPRESSED: "[data-test-id='uiComponentTimelineItem-11'] .fs-card.activity-card",
	ALERT_UNSUPPRESSED: "[data-test-id='uiComponentTimelineItem-12'] .fs-card.activity-card",
	ALERT_CREATE_SUPPRESS: "[data-test-id='uiComponentTimelineItem-16'] .fs-card.activity-card .list-items li",
}

export default create({
	alertCreateText: text(SELECTORS.ALERT_CREATE),
	alertStatusChange: text(SELECTORS.ALERT_STATUS_CHANGE.ONLY),
	alertReopenedUnacknowledge: text(SELECTORS.ALERT_STATUS_CHANGE.ALERT_ACKNOWLEDGE_CHANGE),
	alertAcknowledgeChange: text(SELECTORS.ALERT_ACKNOWLEDGE_CHANGE),
	alertIncidentAssociation: text(SELECTORS.ALERT_INCIDENT_ASSOCIATION),
	alertNoteCreate: text(SELECTORS.ALERT_NOTE_CREATE),
	alertNoteUpdate: text(SELECTORS.ALERT_NOTE_UPDATE),
	alertNoteDestroy: text(SELECTORS.ALERT_NOTE_DESTROY),
	alertRuleExecution: text(SELECTORS.ALERT_RULE_EXECUTION),
	alertWorkflowTitle: text(SELECTORS.ALERT_WORKFLOW_EXECUTION_TITLE),
	alertWorkflowChildActions: collection(SELECTORS.ALERT_WORKFLOW_EXECUTION_LIST),
	alertWebrequest: text(SELECTORS.WEBREQUEST),
	alertTimer: text(SELECTORS.TIMER),
	alertWaitingEvent: text(SELECTORS.WAITING_EVENT),
	alertSuppressionEvent: text(SELECTORS.ALERT_SUPPRESSED_EVENT),
	alertSuppressed: text(SELECTORS.ALERT_SUPPRESSED),
	alertUnsuppressed: text(SELECTORS.ALERT_UNSUPPRESSED),
	alertCreateAndSuppressActions: collection(SELECTORS.ALERT_CREATE_SUPPRESS)
});
