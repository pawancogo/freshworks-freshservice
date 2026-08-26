import { create, isVisible, clickable, collection, text, count } from 'ember-cli-page-object';

export default create({
	goToTaskTab: clickable('#tab_tasks'),
	modalExists: isVisible('.task-modal'),
	dependencyWarningExists: isVisible('[data-test-id="task-dependency-warning"]'),
	dependencyWarningConfirm: clickable('.task-dependency-warning-modal [data-test-id="modal-submit"]'),
	list: collection('.task-list li', {
		markAsComplete: clickable('.task-icon'),
		markAsCompleteExists: isVisible('.task-icon'),
		reOpen: clickable('.task-icon'),
		statusText: text('[data-test-task-item-status]'),
		openTask: clickable('[data-test-task-show-btn]'),
		addTaskBelow: clickable('.add-task-btn'),
		taskWarningTooltip: isVisible('.task-waning-icon')
	}),
	showModalClose: clickable('.task-modal.show [data-test-id="ember-modal-close"]'),
	openTaskActions: clickable('[data-test-task-item-more-trigger]'),
	deleteTask: clickable('[data-test-task-item-more-delete]'),
	moveToTopExists: isVisible('[data-test-task-move-top]'),
	moveToBottomExists: isVisible('[data-test-task-move-bottom]'),
	moveToTop: clickable('[data-test-task-move-top]'),
	moveToBottom: clickable('[data-test-task-move-bottom]'),
	editTask: clickable('[data-test-task-item-more-edit]'),
	confirmDelete: clickable('[data-test-id="modal-submit"]'),
	cancelBtn: clickable('[data-test-id="modal-cancel"]'),
	addTask: clickable('[data-test-add-task-btn]'),
	addTaskButtonExists: isVisible('[data-test-add-task-btn]'),
	dependencyToggle: clickable('[data-test-id="data-test-dependency-toggle"] input'),
	openTaskFilter: clickable('[data-test-task-filter-trigger]'),
	selectedFilterText: text('[data-test-task-filter-trigger]'),
	filterCount: count('[data-test-task-filter-menuitem]'),
	openClosedTasks: clickable('[data-test-id="task-filter-CLOSED_FILTER_STATUS"]'),
	openAllTasks: clickable('[data-test-id="task-filter-ALL_FILTER_STATUS"]'),
	openUnresolvedTasks: clickable('[data-test-id="task-filter-DEFAULT_FILTER_STATUS"]'),
	agentDropdown: collection('[data-test-field-name="ownerId"] .ember-power-select-option', {})
});
