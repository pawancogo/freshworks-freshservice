import {
	create,
	fillable,
	clickable,
	text,
	collection,
	triggerable
} from 'ember-cli-page-object';

export default create({
	searchInput: fillable('input[data-test-id="agent-search"]'),
	clickFilterButton: clickable('#view-query-form-trigger'),
	groupDropdownTrigger: clickable('[formserv-field-name="agent_group_id"] .ember-power-select-trigger'),
	groupDropdownInput: fillable('[formserv-field-name="agent_group_id"] .ember-power-select-trigger .ember-power-select-trigger-multiple-input'),
	clickApplyFilters: clickable('.module-view-query-form-submit'),
	clickResetFilters: clickable('#view-query-form-reset'),
	clickPaginationNext: clickable('#top-pagination-next'),
	agentsList: collection('.settings-table tbody tr', {
		name: text('td .agent-row .name')
	}),
	clickSelectAll: clickable('.settings-table thead th input[type="checkbox"]'),
	triggerBulkUpdate: clickable('.bulk-update-dropdown .bulk-more-trigger'),
	clickFirstWs: clickable('.bulk-more-content .ws-options button:first-child'),
	triggerWsDropdown: clickable('tbody tr:nth-child(2) [formserv-field-name="workSchedule"] .ember-power-select-trigger'),
	selectFirstWs: clickable('tbody tr:nth-child(2) [formserv-field-name="workSchedule"] .ember-power-select-option:first-child'),
	fillLoadInput: fillable('tbody tr:nth-child(2) .load-input-component .load-limit-input'),
	saveLoad: clickable('tbody tr:nth-child(2) .load-input-component .save-btn'),
	cancelLoad: clickable('tbody tr:nth-child(2) .load-input-component .cancel-btn'),
	triggerKeyUpOnSearchField: triggerable('keyup', '[data-test-id="agent-search"]'),
	fillBulkLoadInput: fillable('.bulk-more-content .load-bulk-input input'),
	saveBulkLoad: clickable('.bulk-more-content .load-bulk-input .save-btn'),
	cancelBulkLoad: clickable('.bulk-more-content .load-bulk-input .cancel-btn'),
})
