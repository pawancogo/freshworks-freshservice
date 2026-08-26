import { is, clickable, collection, create, isVisible, text, isPresent } from 'ember-cli-page-object';

const moveToolTitle = '.workspace-migrate-container .page-title';
const zeroMappingsMessage = '.zero-mappings-text';
const sidebar = '.page-sidebar';
const tabsItems = '.tabs__items';
const sideBarHeading = '.page-sidebar .sidebar-heading';
const sidebarPoints = '.sidebar-key-points li';
const addMappingBtn = '[data-test-id="add-mapping-button"]';
const addMappingModal = '.add-mapping-modal';
const addMappingModalChildren = {
	title: addMappingModal + ' #modal-title',
}
const addMappingForm = {
	subHeading: '[data-test-id="map-workspace-heading"]',
	sourceWorkspace: '.mapping-selector .source-workspace-select',
	sourceWorkspaceName: '.mapping-selector .source-workspace-select .ws-name',
	addNewAgentGroupMappingBtn: '[data-test-id="add-new-mapped-group"]',
}
const mappedGroup = '.mapped-group';
const removeMappedGroupBtn = '.remove-button';
const addConditionBtn = '.btn-add-condition';
const saveMappingBtn = '[data-test-id="save-mapping-button"]';
const cancelMappingBtn = '[data-test-id="cancel-mapping-button"]';
const proceedBtn = '.proceed-button';

const applyConditionsBtn = '.conditions-filter-apply-button';
const appliedFilterMsg = '.applied-filter-information-msg';

const setConditionsProceedBtn = '.set-conditions-footer .proceed-button';
const setConditionsCloseBtn = '[data-test-id="set-conditions-close-button"]';
const confirmCloseSetConditionsModalTitle = '.cancel-action-dialog #modal-title';
const confirmCloseInSetConditions = '.cancel-action-dialog [data-test-id="modal-submit"]';

const fieldsMissingModal = '.fields-missing-modal';
const fieldsMissingModalTitle = '.fields-missing-modal-title';
const fieldsMissingImpactWarning = '[data-test-id="impact-warning-alert"]';
const fieldsNotPresentTitle = '[data-test-id="fields-not-present-title"]';
const ticketFieldsValidationPanelTitle = '.ticket-fields-validation-panel .ui-accordion-header-trigger';
const serviceItemValidationPanelTitle = '.service-item-fields-validation-panel .ui-accordion-header-trigger';
const impactAlertTitle = '.impact-alert-title';
const impactAlertBody = '.impact-alert-body';
const fieldsMissingModalProceed = `${fieldsMissingModal} [data-test-id="modal-submit"]`;
const fieldsMissingModalCancel = `${fieldsMissingModal} [data-test-id="modal-cancel"]`;
const impactWarningPoints = '.impact-list li';

const confirmMigrationModal = '.confirm-migration-modal';
const confirmMigrationModalTitle = `${confirmMigrationModal} #modal-title`;
const confirmMigrationModalProceed = `${confirmMigrationModal} [data-test-id="modal-submit"]`;
const confirmMigrationModalCancel = `${confirmMigrationModal} [data-test-id="modal-cancel"]`;
const confirmMigrationModalBackBtn = `${confirmMigrationModal} .back-btn`;

const statusPageContainer = '.status-page-container';
const statusPageHeading = `${statusPageContainer} .status-heading`;
const statusPageInfoMsg = `${statusPageContainer} .status-info`;
const statusPageBackBtn = `[data-test-id="status-page-cta-btn"]`;

const emptyStateContainer = '.empty-states';
const emptyMsg = `${emptyStateContainer} .empty-message`;

const historyTable = '.sync-history-table';
const migrationCardContainer = '.migration-card-container';
const confirmDeleteMapping = '.confirm-delete-mapping-button';
const confirmDeleteDialog = '.delete-mapping-dialog';
const confirmDeleteTitle = `${confirmDeleteDialog} .title`;
const confirmDeleteBody = `${confirmDeleteDialog} .ember-modal-body`;
const moveItemTypeRadios = '.move-item-radio-group .radio-field';

const moveTaskModal = '.move-task-modal';
const moveTaskModalTitle = `${moveTaskModal} #modal-title`;
const moveTaskModalTextContainer = '.move-task-modal-container';
const moveTaskModalProceed = `[data-test-id="modal-submit"]`;
const rule = '.rule-row';
const ruleAttributes = '.ui-rule-attrs';
const removeConditionBtn = '[data-test-id="remove-condition"]';
const conditionErrorMessage = '.error-label';

const targetWorkspace = '.target-workspace-select';
// doesn't include icon
const targetWorkspaceName = '.target-workspace-select .ws-name';
const maxLimitWarning = '.max-limit-warning';
const unresolvedTicketsImpactSection = '[data-test-id="unresolved-tickets-impact"]';

const incidentNotEnabledWarningModal = '.incident-not-enabled-warning-modal';
const incidentNotEnabledWarningModalSubmit = `${incidentNotEnabledWarningModal} [data-test-id="modal-submit"]`;

export default create({
	title: text(moveToolTitle),
	tabs: collection('.migrate-content .tabs__items .tabs__item', {
		title: text('.tab-title'),
		click: clickable(),
		isActive: is('.active'),
	}),
	isTabsVisible: isVisible(tabsItems),
	zeroMappingsMessage: text(zeroMappingsMessage),
	sideBarHeading: text(sideBarHeading),
	isSidebarVisible: isVisible(sidebar),
	sidebarPoints: collection(sidebarPoints, {
		point: text()
	}),
	clickAddMapping: clickable(addMappingBtn),
	migrationCards: collection(migrationCardContainer, {
		editBtn: clickable('.edit-mapping-button'),
		deleteBtn: clickable('.delete-mapping-button'),
	}),
	addMappingModalVisible: isVisible(addMappingModal),
	addMappingModal: {
		title: text(addMappingModalChildren.title),
		subheading: text(addMappingForm.subHeading),
		sourceWorkspaceName: text(addMappingForm.sourceWorkspaceName),
		clickAddNewAgentGroupMappingBtn: clickable(addMappingForm.addNewAgentGroupMappingBtn),
		isAddNewAgentGroupMappingBtnDisabled: is(':disabled', addMappingForm.addNewAgentGroupMappingBtn),
		clickSaveMapping: clickable(saveMappingBtn),
		clickCancelMapping: clickable(cancelMappingBtn),
		mappedGroups: collection(mappedGroup, {
			clickRemoveMappedGroup: clickable(removeMappedGroupBtn),
		}),
	},
	moveItemTypeRadios: collection(moveItemTypeRadios, {
		click: clickable('input'),
		label: text(),
		isSelected: is(':checked', 'input'),
	}),
	isProceedDisabled: is(':disabled', proceedBtn),
	clickProceed: clickable(proceedBtn),
	isClickApplyDisabled: is(':disabled', applyConditionsBtn),
	clickApplyFilter: clickable(applyConditionsBtn),
	isAddConditionBtnDisabled: is(':disabled', addConditionBtn),
	clickAddCondition: clickable(addConditionBtn),
	appliedFilterMsg: text(appliedFilterMsg),
	clickSetConditionsProceed: clickable(setConditionsProceedBtn),
	clickSetConditionsClose: clickable(setConditionsCloseBtn),
	confirmCloseSetConditionsModalTitleVisible: isVisible(confirmCloseSetConditionsModalTitle),
	confirmSetConditionsClose: clickable(confirmCloseInSetConditions),
	isSetConditionsProceedDisabled: is(':disabled', setConditionsProceedBtn),
	fieldsMissingModalTitle: text(fieldsMissingModalTitle),
	fieldsMissingImpactWarning: text(fieldsMissingImpactWarning),
	fieldsMissingImpactWarningPresent: isPresent(fieldsMissingImpactWarning),
	fieldsNotPresentTitle: text(fieldsNotPresentTitle),
	ticketFieldsValidationPanelTitle: text(ticketFieldsValidationPanelTitle),
	serviceItemValidationPanelTitle: text(serviceItemValidationPanelTitle),
	impactAlertTitle: text(impactAlertTitle),
	impactAlertBody: text(impactAlertBody),
	clickFieldsMissingModalProceed: clickable(fieldsMissingModalProceed),
	clickFieldsMissingModalCancel: clickable(fieldsMissingModalCancel),
	confirmMigrationModalTitle: text(confirmMigrationModalTitle),
	clickConfirmMigrationModalProceed: clickable(confirmMigrationModalProceed),
	clickConfirmMigrationModalCancel: clickable(confirmMigrationModalCancel),
	clickConfirmMigrationModalBack: clickable(confirmMigrationModalBackBtn),
	impactWarningPoints: collection(impactWarningPoints, {
		point: text()
	}),
	statusPageHeading: text(statusPageHeading),
	statusPageInfoMsg: text(statusPageInfoMsg),
	clickStatusPageBack: clickable(statusPageBackBtn),
	isStatusPageContainerVisible: isVisible(statusPageContainer),
	isEmptyStateContainerVisible: isVisible(emptyStateContainer),
	emptyMsg: text(emptyMsg),
	isSyncHistoryTableVisible: isVisible(historyTable),
	confirmDeleteMapping: clickable(confirmDeleteMapping),
	confirmDeleteMappingTitle: text(confirmDeleteTitle),
	confirmDeleteMappingBody: text(confirmDeleteBody),
	moveTaskModalVisible: isVisible(moveTaskModal),
	moveTaskModalTitle: text(moveTaskModalTitle),
	moveTaskModalTextContainer: text(moveTaskModalTextContainer),
	clickMoveTaskModalProceed: clickable(moveTaskModalProceed),
	conditionRules: collection(rule, {
		clickRemoveCondition: clickable(removeConditionBtn),
		errorMessage: text(` + ${conditionErrorMessage}`)
	}),
	conditionRuleAttributes: collection(ruleAttributes, {}),
	targetWorkspace: text(targetWorkspace),
	targetWorkspaceName: text(targetWorkspaceName),
	isMaxLimitWarningPresent: isVisible(maxLimitWarning),
	unresolvedTicketsImpactSectionPresent: isPresent(unresolvedTicketsImpactSection),
	incidentNotEnabledWarningModalVisible: isVisible(incidentNotEnabledWarningModal),
	clickIncidentNotEnabledWarningModalSubmit: clickable(incidentNotEnabledWarningModalSubmit),
});
