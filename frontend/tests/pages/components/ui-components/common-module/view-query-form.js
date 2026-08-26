import { create, isVisible, text, count, clickable } from 'ember-cli-page-object';

export default create({
	workspaceSelectionShown: isVisible('[data-test-field-name="workspace_id"]'),
	selectedWorkspace: text('[data-test-field-name="workspace_id"] .ember-power-select-selected-item .ws-name'),
	filterFieldsCount: count('.fieldset-wrapper .form-field'),
	applyFilter: clickable('.module-view-query-form-submit'),
	moniteredByShown: isVisible('.module-view-query-form-monitored-by'),
	discardChanges: {
		visible: isVisible('#view-query-form-reset'),
		click: clickable('#view-query-form-reset')
	},
	watcher: {
		resetChanges: clickable('#view-query-form-remove-filter')
	},
	dateRange: {
		open: clickable('.date-range-text-field'),
		select: clickable('.date-range-dropdown-content .btn-primary')
	},
	toggleSidebar: clickable('#view-query-form-trigger'),
	statusPageIncidentField: {
		scope: '[data-test-field-name="status_page_incident_id"]'
	},
	selectedWorkspaces: {
		scope: '[data-test-field-name="workspace_id"] .ember-power-select-multiple-options',
		count: count('.ember-power-select-multiple-option')
	}
});
