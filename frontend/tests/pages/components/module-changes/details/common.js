import { property, create, isVisible, clickable, fillable, hasClass, text, collection } from 'ember-cli-page-object';

const SELECTORS = {
	MORE_TABS_BTN: '[data-test-multitab-morebtn]',
	ASSET_TAB_ID: '#tab_assets',
	TASKS_TAB_ID: '#tab_tasks',
	ASSOCIATE_ASSET_BTN: '[data-id="associate-assets-btn"]',

	APPROVALS_TAB_ID: '#tab_approvals',
	REQ_FOR_APPROVAL_BTN: '[data-test-id="cab-dropdown-container"]',

	ACTIVE_TAB: '[data-test-multitab-navitem][aria-selected="true"]',

	ASSET_COLLISION_WARNING_MODAL: '[data-test-id="asset-collision-confirm"]',
	ASSET_COLLISION_CONFIRM_BTN: '.asset-collision-submit-btn',
	ATTACHMENT_DELETE_BTN: '[data-test-id="change-attachment-container"] [data-test-id="delete-confirm"]',
  ATTACHMENT_DOWNLOAD_BTN: '[data-test-id="change-attachment-container"] [data-test-id="download-confirm"]',
	PLANNING_FIELDS: {
		REASON_FOR_CHANGE: '[data-test-field-name="planning-field-change_reason"]',
		IMPACT: '[data-test-field-name="planning-field-change_impact"]',
		ROLLOUT_PLAN: '[data-test-field-name="planning-field-change_plan"]',
		BACKOUT_PLAN: '[data-test-field-name="planning-field-backout_plan"]',
		GLOBAL_PF_1: '[data-test-field-name="planning-field-cf_cfp_custom_planning_field_1"]',
		GLOBAL_PF_2: '[data-test-field-name="planning-field-cf_cfp_custom_planning_field_2"]',
		TEST_WS_PF_1: '[data-test-field-name="planning-field-cf_cfp_wf_custom_planning_field_1"]',
	},
	TASKS: {
		ADD_TASK_BTN: '#add-task',
		TASK_ACTIONS_BTN: '.task-more-btn',
		EDIT_TASK_STATUS_DROPDOWN: '[data-test-task-item]:first-child .status-dropdown .ember-power-select-trigger',
		DELETE_TASK_BTN: '[data-test-task-item-more-delete]',
		TASK_F2S_DEPENDENCY_TOGGLE: '.add-task-header .toggle-switch .ember-checkbox',
		MOVE_TO_BOTTOM_MENU: '[data-test-task-move-bottom]',
		STACK_RANK_INPUT: '.task-stack-rank input',
		DRAG_HANDLE: '.task-list-container .dragSortList'
	},
	QUICK_NAVIGATION: {
		NAV_BAR: '.change-details-sidebar .tcpr-widgets-icon',
		MW_ICON: '.change-mw-icon'
	},
	MAINTENANCE_WINDOW_CONTAINER: '.change-details-sidebar .maintenance-window-container',
	MAINTENANCE_WINDOW_SIDEMODAL: {
		FIRST_CARD: '.radio-list-field-wrapper ul li:first-child input',
		SUBMIT: '[data-test-id="modal-submit"]'
	},
	REMOVE_MAINTENANCE_WINDOW: {
		BTN: 'button[data-test-id="remove-maintenance-window"]',
		CONFIRMATION_MODAL: '.ember-modal-dialog.remove-maintenance-modal',
		CONFIRMATION_MODAL_SUBMIT: '.ember-modal-dialog.remove-maintenance-modal button[data-test-id="modal-submit"]'
	},
}

export default create({
	clickMoreTabsBtn: clickable(SELECTORS.MORE_TABS_BTN),
	isAssetTabVisible: isVisible(SELECTORS.ASSET_TAB_ID),
	isTasksTabVisible: isVisible(SELECTORS.TASKS_TAB_ID),
	isMoveToBottomMenuVisible: isVisible(SELECTORS.TASKS.MOVE_TO_BOTTOM_MENU),
	clickAssetTab: clickable(SELECTORS.ASSET_TAB_ID),
	isAssociateAssetBtnDisabled: property('disabled', SELECTORS.ASSOCIATE_ASSET_BTN),

	clickTasksTab: clickable(SELECTORS.TASKS_TAB_ID),
	isAddTaskBtnVisisble: isVisible(SELECTORS.TASKS.ADD_TASK_BTN),
	isDragHandleVisible: isVisible(SELECTORS.TASKS.DRAG_HANDLE),
	isAddTaskDisabled: property('disabled', SELECTORS.TASKS.ADD_TASK_BTN),
	clickAddTaskBtn: clickable(SELECTORS.TASKS.ADD_TASK_BTN),
	clickTasksActionsBtn: clickable(SELECTORS.TASKS.TASK_ACTIONS_BTN),
	isEditTaskStatusDisabled: isVisible(SELECTORS.TASKS.EDIT_TASK_STATUS_DROPDOWN + '[aria-disabled="true"]'),
	isDeleteTaskButtonDisabled: property('disabled', SELECTORS.TASKS.DELETE_TASK_BTN),

	isF2SDependencyToggleDisabled: property('disabled', SELECTORS.TASKS.TASK_F2S_DEPENDENCY_TOGGLE),
	stackRankInput: collection(SELECTORS.TASKS.STACK_RANK_INPUT, {
		isDisabled: property('disabled', '')
	}),

	clickApprovalsTab: clickable(SELECTORS.APPROVALS_TAB_ID),
	isApprovalsTabActive: hasClass('active', SELECTORS.APPROVALS_TAB_ID),
	isRequestForApprovalBtnVisible: isVisible(SELECTORS.REQ_FOR_APPROVAL_BTN),

	clickAssociateAssetBtn: clickable(SELECTORS.ASSOCIATE_ASSET_BTN),
	isAssetCollisionWarningVisible: isVisible(SELECTORS.ASSET_COLLISION_WARNING_MODAL),
	clickAssetCollisionConfirmBtn: clickable(SELECTORS.ASSET_COLLISION_CONFIRM_BTN),

	isAttachmentDeleteBtnVisible: isVisible(SELECTORS.ATTACHMENT_DELETE_BTN),
  isAttachmentDownloadBtnVisible: isVisible(SELECTORS.ATTACHMENT_DOWNLOAD_BTN),

	planningFields: {
		reasonForChange: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.REASON_FOR_CHANGE),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.REASON_FOR_CHANGE + ' .required.star'),
		},
		impact: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.IMPACT),
			isDisabled: isVisible(SELECTORS.PLANNING_FIELDS.IMPACT + ' .disabled-desc'),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.IMPACT + ' .required.star')
		},
		rolloutPlan: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.ROLLOUT_PLAN),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.ROLLOUT_PLAN + ' .required.star')
		},
		backoutPlan: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.BACKOUT_PLAN),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.BACKOUT_PLAN + ' .required.star')
		},
		globalPF1: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_1),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_1 + ' .required.star'),
			openEditor: clickable(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_1 + ' button.planning-field-empty'),
			fillValue: fillable(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_1 + ' .froala-editor-container .fr-wrapper .fr-element'),
			clickSave: clickable(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_1 + ' button.save-btn'),
			hasError: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_1 + '.form-field--has-errors')
		},
		globalPF2: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2 + ' .required.star'),
			isDisabled: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2 + ' .disabled-desc'),
			openEditor: clickable(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2 + ' button.planning-field-empty'),
			fillValue: fillable(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2 + ' .froala-editor-container .fr-wrapper .fr-element'),
			clickSave: clickable(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2 + ' button.save-btn'),
			hasError: isVisible(SELECTORS.PLANNING_FIELDS.GLOBAL_PF_2 + '.form-field--has-errors')
		},
		testWSPF1: {
			isVisible: isVisible(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1),
			isRequired: isVisible(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1 + ' .required.star'),
			isDisabled: isVisible(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1 + ' .disabled-desc'),
			hasError: isVisible(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1 + '.form-field--has-errors'),
			openEditor: clickable(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1 + ' button.planning-field-empty'),
			fillValue: fillable(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1 + ' .froala-editor-container .fr-wrapper .fr-element'),
			clickSave: clickable(SELECTORS.PLANNING_FIELDS.TEST_WS_PF_1 + ' button.save-btn'),
		}
	},

	maintenanceWindow: {
		isAssociationPresent: isVisible(SELECTORS.MAINTENANCE_WINDOW_CONTAINER + ' .view-maintenance-window'),
		isRequired: isVisible(SELECTORS.MAINTENANCE_WINDOW_CONTAINER + ' .required.star'),
		clickAddBtn: clickable(SELECTORS.MAINTENANCE_WINDOW_CONTAINER + ' button#add-maintenance-window'),
		clickRemoveBtn: clickable(SELECTORS.REMOVE_MAINTENANCE_WINDOW.BTN),
		hasError: isVisible(SELECTORS.MAINTENANCE_WINDOW_CONTAINER + ' > .error-msg'),
		removeConfirmationModal: {
			isVisible: isVisible(SELECTORS.REMOVE_MAINTENANCE_WINDOW.CONFIRMATION_MODAL),
			clickSubmit: clickable(SELECTORS.REMOVE_MAINTENANCE_WINDOW.CONFIRMATION_MODAL_SUBMIT)
		},
		sideModal: {
			firstCard: {
				click: clickable(SELECTORS.MAINTENANCE_WINDOW_SIDEMODAL.FIRST_CARD)
			},
			clickSubmit: clickable(SELECTORS.MAINTENANCE_WINDOW_SIDEMODAL.SUBMIT)
		}
	},

	quickNavigation: {
		exists: isVisible(SELECTORS.QUICK_NAVIGATION.NAV_BAR),
		mwIconExists: isVisible(`${SELECTORS.QUICK_NAVIGATION.NAV_BAR} ${SELECTORS.QUICK_NAVIGATION.MW_ICON}`)
	},

	activeTab: {
		title: text(SELECTORS.ACTIVE_TAB + ' .tab-title')
	}
});
