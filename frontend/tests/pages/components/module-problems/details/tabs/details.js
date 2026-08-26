import { property, clickable, create, isVisible, text, count, fillable, collection } from 'ember-cli-page-object';

const SELECTORS = {
	MORE_TABS_BTN: '[data-test-multitab-morebtn]',
	ASSET_TAB_ID: '#tab_assets',
	TASKS_TAB_ID: '#tab_tasks',
	PERMANENT_SOLUTION_ADD: '[data-test-id="add-permanent-solution"]',
	WORKAROUND_ADD: '[data-test-id="add-workaround"]',
	INSERT_SOLUTION_FROM_MODAL: '.ember-modal-dialog.insert-solution-modal [data-test-id="insert-content-btn"]',
	
	SOLUTION_CARD: '[data-test-id="linked-solution-card"]',
	SOLUTION_TYPE: '[data-test-id="linked-solution-type"]',
	
	SOLUTION_ACTIONS_BTN: '[data-test-id="solution-actions"] .btn',
	PERM_SOLUTION_ACTION_EDIT_BTN: '[data-test-id="edit-permanent-solution-btn"]',
	WORKAROUND_ACTION_EDIT_BTN: '[data-test-id="edit-workaround-btn"]',
	PERM_SOLUTION_ACTION_DETACH_BTN: '[data-test-id="detach-permanent-solution-btn"]',
	WORKAROUND_ACTION_DETACH_BTN: '[data-test-id="detach-workaround-btn"]',
	
	SOLUTION_TITLE: '[data-test-id="linked-solution-title"]',
	SOLUTION_DESC: '[data-test-id="linked-solution-description"]',
	SOLUTION_ATTACHMENTS: '[data-test-id="attached-file"]',

	PLANNING_FIELDS: {
		CAUSE: '[data-test-id="planning-field-problem_cause"]',
		IMPACT: '[data-test-id="planning-field-problem_impact"]',
		SYMPTOM: '[data-test-id="planning-field-problem_symptom"]'
	},

	TASKS: {
		ADD_TASK_BTN: '#add-task',
		TASK_ACTIONS_BTN: '.task-more-btn',
		EDIT_TASK_STATUS_DROPDOWN: '[data-test-task-item]:first-child .status-dropdown .ember-power-select-trigger',
		DELETE_TASK_BTN: '[data-test-task-item-more-delete]',
		DELETE_TASK_DISABLED_TOOLTIP: '.task-btn-disabled-tooltip',
		TASK_SHOW_BTN: '[data-test-task-show-btn]',
		TASK_MODAL_STATUS_DROPDOWN: '.task-status-menu .ember-basic-dropdown .ember-basic-dropdown-trigger',
		TASK_F2S_DEPENDENCY_TOGGLE: '.add-task-header .toggle-switch .ember-checkbox',
		MOVE_TO_BOTTOM_MENU: '[data-test-task-move-bottom]',
		STACK_RANK_INPUT: '.task-stack-rank input',
		DRAG_HANDLE: '.task-list-container .dragSortList'
	}
}

export default create({
	clickMoreTabsBtn: clickable(SELECTORS.MORE_TABS_BTN),
	isAssetTabVisible: isVisible(SELECTORS.ASSET_TAB_ID),
	isTasksTabVisible: isVisible(SELECTORS.TASKS_TAB_ID),
	clickTasksTab: clickable(SELECTORS.TASKS_TAB_ID),

	isAddTaskBtnVisisble: isVisible(SELECTORS.TASKS.ADD_TASK_BTN),
	isAddTaskDisabled: property('disabled', SELECTORS.TASKS.ADD_TASK_BTN),
	isMoveToBottomMenuVisible: isVisible(SELECTORS.TASKS.MOVE_TO_BOTTOM_MENU),
	isDragHandleVisible: isVisible(SELECTORS.TASKS.DRAG_HANDLE),
	clickAddTaskBtn: clickable(SELECTORS.TASKS.ADD_TASK_BTN),

	clickTasksActionsBtn: clickable(SELECTORS.TASKS.TASK_ACTIONS_BTN),
	clickTaskShowBtn: clickable(SELECTORS.TASKS.TASK_SHOW_BTN),

	isEditTaskStatusDisabled: isVisible(SELECTORS.TASKS.EDIT_TASK_STATUS_DROPDOWN + '[aria-disabled="true"]'),
	isEditTaskModalDisabled: isVisible(SELECTORS.TASKS.TASK_MODAL_STATUS_DROPDOWN + '[aria-disabled="true"]'),
	isF2SDependencyToggleDisabled: property('disabled', SELECTORS.TASKS.TASK_F2S_DEPENDENCY_TOGGLE),
	stackRankInput: collection(SELECTORS.TASKS.STACK_RANK_INPUT, {
		isDisabled: property('disabled', '')
	}),

	isDeleteTaskButtonDisabled: property('disabled', SELECTORS.TASKS.DELETE_TASK_BTN),
	isDeleteTaskDisabledTooltipVisible: isVisible(SELECTORS.TASKS.DELETE_TASK_DISABLED_TOOLTIP),

	openPermanentSolutionModal: clickable(SELECTORS.PERMANENT_SOLUTION_ADD),
	openWorkaroundSolutionModal: clickable(SELECTORS.WORKAROUND_ADD),

	insertSolutionContent: clickable(SELECTORS.INSERT_SOLUTION_FROM_MODAL),

	linkedSolutionCardExists: isVisible(SELECTORS.SOLUTION_CARD),
	solutionTypeText: text(SELECTORS.SOLUTION_TYPE),
	solutionActionsBtnCount: count(SELECTORS.SOLUTION_ACTIONS_BTN),
	solutionTitleText: text(SELECTORS.SOLUTION_TITLE),
	solutionDescText: text(SELECTORS.SOLUTION_DESC),
	solutionAttachmentsCount: count(SELECTORS.SOLUTION_ATTACHMENTS),
	permSolutionActionEditBtnExists: isVisible(SELECTORS.PERM_SOLUTION_ACTION_EDIT_BTN),
	clickPermSolutionActionEditBtn: clickable(SELECTORS.PERM_SOLUTION_ACTION_EDIT_BTN),
	clickPermSolutionActionDetachBtn: clickable(SELECTORS.PERM_SOLUTION_ACTION_DETACH_BTN),
	clickWorkaroundActionEditBtn: clickable(SELECTORS.WORKAROUND_ACTION_EDIT_BTN),
	clickWorkaroundActionDetachBtn: clickable(SELECTORS.WORKAROUND_ACTION_DETACH_BTN),

	planningFields: {
		cause: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.CAUSE),
			isRequired: isVisible(`${SELECTORS.PLANNING_FIELDS.CAUSE} .required.star`),
			isDisabled: isVisible(`${SELECTORS.PLANNING_FIELDS.CAUSE} .disabled-desc`),
			hasError: isVisible(SELECTORS.PLANNING_FIELDS.CAUSE + '.form-field--has-errors')
		},
		impact: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.IMPACT),
			isRequired: isVisible(`${SELECTORS.PLANNING_FIELDS.IMPACT} .required.star`),
			isDisabled: isVisible(`${SELECTORS.PLANNING_FIELDS.IMPACT} .disabled-desc`),
			hasError: isVisible(SELECTORS.PLANNING_FIELDS.IMPACT + '.form-field--has-errors'),
			openEditor: clickable(SELECTORS.PLANNING_FIELDS.IMPACT + ' button.planning-field-empty'),
			fillValue: fillable(SELECTORS.PLANNING_FIELDS.IMPACT + ' .froala-editor-container .fr-wrapper .fr-element'),
			clickSave: clickable(SELECTORS.PLANNING_FIELDS.IMPACT + ' button.save-btn')
		},
		symptom: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.SYMPTOM),
			isRequired: isVisible(`${SELECTORS.PLANNING_FIELDS.SYMPTOM} .required.star`),
			isDisabled: isVisible(`${SELECTORS.PLANNING_FIELDS.SYMPTOM} .disabled-desc`),
			hasError: isVisible(SELECTORS.PLANNING_FIELDS.SYMPTOM + '.form-field--has-errors')
		}
	},

	solutionFields: {
		permanentSolution: {
			isVisible: isVisible(SELECTORS.PERMANENT_SOLUTION_ADD),
			isRequired: isVisible(`${SELECTORS.PERMANENT_SOLUTION_ADD} .required.star`),
			isDisabled: isVisible(`${SELECTORS.PERMANENT_SOLUTION_ADD}.disabled-add-solution`),
			hasError: isVisible(`${SELECTORS.PERMANENT_SOLUTION_ADD} ~ .error-msg`)
		},
		workaround: {
			isVisible: isVisible(SELECTORS.WORKAROUND_ADD),
			isRequired: isVisible(`${SELECTORS.WORKAROUND_ADD} .required.star`),
			isDisabled: isVisible(`${SELECTORS.WORKAROUND_ADD}.disabled-add-solution`),
			hasError: isVisible(`${SELECTORS.WORKAROUND_ADD} ~ .error-msg`)
		}
	}
});
