import { attribute, create, isVisible, text, clickable, fillable, count, collection, is } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

export default create({
	hasBreadCrumbs: isVisible('#header-page-title-container'),
	hasNewChangeForm: isVisible('.new-change-form-container'),
	hasAttachFiles: isVisible('[data-test-id="change-new-form-attach-files"]'),
	hasAssociateAsset: isVisible('[data-test-id="ticket-new-form-associate-asset"]'),
	hasSubjectFieldError: isVisible('[data-test-field-name="subject"] .form-field--errors'),

	// Widgets
	hasAppsIconPane: isVisible('.change-new-sidebar .tcpr-widgets'),
	hasEmptyAppStateInSidebar: isVisible('.change-new-sidebar .empty-app-message-container'),
	hasChangeNewWithSidebar: isVisible('.new-change-page-with-sidebar'),
	hasChangeNewSidebar: isVisible('.change-new-sidebar'),

	// Default fields
	hasWorkspace: isVisible('[data-test-field-name="workspaceId"]'),
	hasRequester: isVisible('[data-test-field-name="requesterId"]'),
	hasAddNewRequesterLink: isVisible('[data-test-field-name="requesterId"] .add-new-requester-btn'),
	hasSubject: isVisible('[data-test-field-name="subject"]'),
	subjectText: text('[data-test-field-name="subject"] input'),
	hasChangeType: isVisible('[data-test-field-name="changeType"]'),
	hasStatus: isVisible('[data-test-field-name="status"]'),
	isStatusDisabled: attribute('aria-disabled', '[data-test-field-name="status"] .ember-basic-dropdown-trigger'),
	isPriorityDisabled: attribute('aria-disabled', '[data-test-field-name="priority"] .ember-basic-dropdown-trigger'),
	hasPriority: isVisible('[data-test-field-name="priority"]'),
	hasImpact: isVisible('[data-test-field-name="impact"]'),
	hasRisk: isVisible('[data-test-field-name="risk"]'),
	hasGroup: isVisible('[data-test-field-name="groupId"]'),
	hasAssignedTo: isVisible('[data-test-field-name="responderId"]'),
	hasDescription: isVisible('[data-test-field-name="description"]'),
	hasPlannedStartDate: isVisible('[data-test-field-name="plannedStartDate"]'),
	hasPlannedEndDate: isVisible('[data-test-field-name="plannedEndDate"]'),
	hasDepartment: isVisible('[data-test-field-name="departmentId"]'),
	departmentText: text('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	isDepartmentSelected: isVisible('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	hasCategory: isVisible('[data-test-field-name="category"]'),
	hasMaintenanceWindow: isVisible('[data-test-field-name="changeWindowId"]'),
	hasMaintenanceWindowPlannedDateUpdateHint: isVisible('[data-test-id="mw_planned_dates_hint"]'),
	hasPlannedEffort: isVisible('[data-test-field-name="plannedEffort"]'),

	// custom fields
	hasCustomTextField: isVisible('[data-test-field-name="customFields.custom_text"]'),
	hasCustomParaField: isVisible('[data-test-field-name="customFields.custom_paragraph"]'),
	hasCustomCheckboxField: isVisible('[data-test-field-name="customFields.custom_checkbox"]'),
	hasCustomNumberField: isVisible('[data-test-field-name="customFields.custom_number"]'),

	// form field buttons
	cancelBtn: clickable('[data-test-id="new-change-cancel"]'),
	saveBtn: clickable('[data-test-id="new-change-form-submit"]'),
	associateAssetBtn: clickable('[data-test-id="ticket-new-form-associate-asset"]'),

	// fillable fields
	fillSubject: fillable('[data-test-field-name="subject"] input'),
	fillDescription: fillable('.froala-editor-container .fr-element'),
	fillCustomTextField: fillable('[data-test-field-name="customFields.custom_text"] input'),
	fillCustomParaField: fillable('[data-test-field-name="customFields.custom_paragraph"] textarea'),
	fillCustomNumberField: fillable('[data-test-field-name="customFields.custom_number"] input'),

	// clickable fields
	toggleCustomCheckboxField: clickable('[data-test-field-name="customFields.custom_checkbox"] input'),
	openCustomDropdown: clickable('[data-test-field-name="customFields.custom_dropdown"] .ember-basic-dropdown-trigger'),
	openMaintenanceWindowDropdown: clickable('[data-test-field-name="changeWindowId"] .ember-basic-dropdown-trigger'),
	clearPlannedStartDate: clickable('[data-test-field-name="plannedStartDate"] .date-time-picker-wrapper button'),
	clearPlannedEndDate: clickable('[data-test-field-name="plannedEndDate"] .date-time-picker-wrapper button'),
	clickBreadcrumb: clickable('.long-breadcrumbs .breadcrumb-item[data-test-id=go-to-list-page]'),

	// matching windows
	isBlackoutWindowWarningVisible: isVisible('[data-test-id="new-change-blackout-window-confirm"]'),
	isMaintenanceWindowConfirmationVisible: isVisible('[data-test-id="new-change-maintenance-window-confirm"]'),
	isMaintenanceWindowRequired: isVisible('[data-test-field-name="changeWindowId"] .star'),
	isAssetCollisionWarningVisible: isVisible('[data-test-id="asset-collision-confirm"]'),
	blackoutWindowSubmitBtn: clickable('.blackout-window-submit-btn'),
	maintenanceWindowSkipBtn: clickable('[data-test-id="skip-maintenance-window-btn"]'),
	maintenanceWindowAssociateBtn: clickable('[data-test-id="associate-maintenance-window-btn"]'),
	assetCollisionWindowSubmitBtn: clickable('.asset-collision-submit-btn'),

	// field selectors
	workspaceFieldSelector: '[data-test-field-name="workspaceId"]',

	allFormFieldLabels: collection('.form-field[data-test-field-name] .form-field--label'),
	visibleRequiredFieldLabels: getter(function () {
		return this.allFormFieldLabels
			.filter((el) => el.isVisible)
			.map((el) => el.text)
			.filter((text) => text.includes('*'))
	}),

	allTypesOfFields: getter(function () {
		const defaultFields = [this.hasRequester, this.hasAddNewRequesterLink, this.hasSubject, this.hasDescription, this.hasStatus,
			this.hasImpact, this.hasPriority, this.hasRisk, this.hasGroup, this.hasAssignedTo, this.hasDepartment,  this.hasCategory,
			this.hasPlannedEndDate, this.hasPlannedStartDate, this.hasMaintenanceWindow];

		const customFields = [this.hasCustomTextField, this.hasCustomParaField, this.hasCustomCheckboxField, this.hasCustomNumberField];

		const additionalFields = [this.hasAssociateAsset, this.hasAttachFiles];

		return {
			default: defaultFields,
			custom: customFields,
			additional: additionalFields
		};
	}),

	assetCard: collection('[data-test-id="asset-card"]'),
	removeChangePlanAttachment: collection('[data-test-id="change_plan"] [data-test-id="attached-file"]', {
		deleteFile: clickable('.delete-file')
	}),

	// Planning fields

	numAllPlanningFields: count('.planning-fields-container .planning-field'),

	reasonForChange_isVisible: isVisible('[data-test-id="change_reason"]'),
	reasonForChange_isRequired: isVisible('[data-test-id="change_reason"] .required'),
	reasonForChange_isDisabled: is(':disabled', '[data-test-id="change_reason"] button.planning-field-empty'),
	reasonForChange_editor_isDisabled: isVisible('[data-test-id="change_reason"] .froala-editor-container .fr-wrapper .fr-disabled'),
	reasonForChange_hasError: isVisible('[data-test-id="change_reason"].field-error.form-field--has-errors'),
	fill_reasonForChange: fillable('[data-test-id="change_reason"] .froala-editor-container .fr-wrapper .fr-element'),
	click_reasonForChange: clickable('[data-test-id="change_reason"] button.planning-field-empty'),

	changeImpact_isVisible: isVisible('[data-test-id="change_impact"]'),
	changeImpact_isRequired: isVisible('[data-test-id="change_impact"] .required'),
	changeImpact_isDisabled: is(':disabled', '[data-test-id="change_impact"] button.planning-field-empty'),
	changeImpact_editor_isDisabled: isVisible('[data-test-id="change_impact"] .froala-editor-container .fr-wrapper .fr-disabled'),
	changeImpact_hasError: isVisible('[data-test-id="change_impact"].field-error.form-field--has-errors'),
	fill_changeImpact: fillable('[data-test-id="change_impact"] .froala-editor-container .fr-wrapper .fr-element'),

	changePlan_isVisible: isVisible('[data-test-id="change_plan"]'),
	changePlan_isRequired: isVisible('[data-test-id="change_plan"] .required'),
	changePlan_isDisabled: is(':disabled', '[data-test-id="change_plan"] button.planning-field-empty'),
	changePlan_editor_isDisabled: isVisible('[data-test-id="change_plan"] .froala-editor-container .fr-wrapper .fr-disabled'),
	changePlan_hasError: isVisible('[data-test-id="change_plan"].field-error.form-field--has-errors'),
	fill_changePlan: fillable('[data-test-id="change_plan"] .froala-editor-container .fr-wrapper .fr-element'),
	click_changePlan: clickable('[data-test-id="change_plan"] button.planning-field-empty'),

	backoutPlan_isVisible: isVisible('[data-test-id="backout_plan"]'),
	backoutPlan_isRequired: isVisible('[data-test-id="backout_plan"] .required'),
	backoutPlan_isDisabled: is(':disabled', '[data-test-id="backout_plan"] button.planning-field-empty'),
	backoutPlan_editor_isDisabled: isVisible('[data-test-id="backout_plan"] .froala-editor-container .fr-wrapper .fr-disabled'),
	backoutPlan_hasError: isVisible('[data-test-id="backout_plan"].field-error.form-field--has-errors'),
	fill_backoutPlan: fillable('[data-test-id="backout_plan"] .froala-editor-container .fr-wrapper .fr-element'),

	globalCustomPlanningField1_isVisible: isVisible('[data-test-id="cf_cfp_custom_planning_field_1"]'),
	globalCustomPlanningField1_isRequired: isVisible('[data-test-id="cf_cfp_custom_planning_field_1"] .required'),
	globalCustomPlanningField1_isDisabled: is(':disabled', '[data-test-id="cf_cfp_custom_planning_field_1"] button.planning-field-empty'),
	globalCustomPlanningField1_editor_isDisabled: isVisible('[data-test-id="cf_cfp_custom_planning_field_1"] .froala-editor-container .fr-wrapper .fr-disabled'),
	globalCustomPlanningField1_hasError: isVisible('[data-test-id="cf_cfp_custom_planning_field_1"].field-error.form-field--has-errors'),
	fill_globalCustomPlanningField1: fillable('[data-test-id="cf_cfp_custom_planning_field_1"] .froala-editor-container .fr-wrapper .fr-element'),

	globalCustomPlanningField2_isVisible: isVisible('[data-test-id="cf_cfp_custom_planning_field_2"]'),
	globalCustomPlanningField2_isRequired: isVisible('[data-test-id="cf_cfp_custom_planning_field_2"] .required'),
	globalCustomPlanningField2_isDisabled: is(':disabled', '[data-test-id="cf_cfp_custom_planning_field_2"] button.planning-field-empty'),
	globalCustomPlanningField2_editor_isDisabled: isVisible('[data-test-id="cf_cfp_custom_planning_field_2"] .froala-editor-container .fr-wrapper .fr-disabled'),
	globalCustomPlanningField2_hasError: isVisible('[data-test-id="cf_cfp_custom_planning_field_2"].field-error.form-field--has-errors'),
	fill_globalCustomPlanningField2: fillable('[data-test-id="cf_cfp_custom_planning_field_2"] .froala-editor-container .fr-wrapper .fr-element'),
	click_globalCustomPlanningField2: clickable('[data-test-id="cf_cfp_custom_planning_field_2"] button.planning-field-empty')
});
