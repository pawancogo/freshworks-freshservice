import { module, test } from 'qunit';

import { render, getContext, settled } from '@ember/test-helpers';
import { A } from '@ember/array';
import { set, setProperties } from '@ember/object';

import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import SummaryPageObject from 'freshservice/tests/pages/components/module-changes/details/summary';
import ChangeWindowPageObject from 'freshservice/tests/pages/components/module-changes/details/maintenance-window';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { addAgentsAndGroupsIntoWs, mockAgentsGroupsData, wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import { TCPR_PRIORITY_MAPPING } from 'freshservice/constants/property';
import { APPROVAL_ID_BY_KEY, APPROVAL_TRANS_PATH_BY_ID, APPROVAL_KEY_BY_ID } from 'freshservice/constants/common/approvals';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { calculateDueByDateMenuPosition } from 'freshservice/utils/sla-status';


function setupApprovalData() {
	const context = getContext();
	const memberData = A(context.server.db.agents).findBy('id', '1');
	const userData = A(context.server.db.agents).findBy('id', '2');

	const memberServerData = context.server.create('agent', { ...memberData });
	const userServerData = context.server.create('agent', { ...userData });

	return {
		id: 20,
		member_id: memberData.id,
		member_name: memberData.name,
		member: memberServerData,
		user_id: userData.id,
		user: userServerData
	}
}

async function setupEsmCase() {
	const context = getContext();
	context.transformAgentGroup = (agents, groups) => {
		addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
		addAgentsAndGroupsIntoWs(agents, groups, 3, 2, 2);
		addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
	}

	await mockAgentsGroupsData.bind(context)();

	const TEST_ESM_ACCOUNT = wsAccountSetup(context.server, context.store);

	stubCurrentAccount({
		...TEST_ESM_ACCOUNT,
		isAMSEnabledWorkspace() {
			return true;
		}
	});

	const changeServerData = context.server.create('change', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow');

	const changeModel = await context.store.findRecord('change', changeServerData.id, { include: 'requester' });
	setProperties(context, {
		model: changeModel,
		currentEntity: changeModel.toJSON()
	});
}

const summaryFieldCustomLabels = {
	'priority': 'Importance',
	'planned_start_date': 'Plan Begin Date',
	'planned_end_date': 'Plan Finish Date',
	'change_window': 'Continuity Window'
};

const summaryFieldDefaultLabels = {
	'priority': 'Priority',
	'planned_start_date': 'Planned Start Date',
	'planned_end_date': 'Planned End Date',
	'change_window': 'Maintenance Window'
};

module('Integration | Component | module-changes/details/summary', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.fetch = this.owner.lookup('service:fetch');

		this.moduleFields = this.owner.lookup('service:module-fields');

		this.server.loadFixtures('agents');
		this.server.loadFixtures('requesters');
		this.server.createList('maintenance-window', 10, 'withWindowStartEndDates');

		let ws = this.server.create('workspace');
		this.store.pushPayload({ workspace: [ws] });

		stubCurrentUser();

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		const updateCurrentEntityFn = (updatedModel) => { set(this, 'currentEntity', updatedModel) };
		const updateMatchingWindowsFn = (updatedModel) => { set(this, 'matchingWindows', updatedModel) };

		const noOp = () => {};
		const datePosition = (trigger) => calculateDueByDateMenuPosition(trigger, this.isRTL);

		const extendedApprovalData = setupApprovalData();
		this.server.create('approval', 'asRequested', extendedApprovalData);

		setProperties(this, {
			changeServerData: changeServerData,
			extendedApprovalData: extendedApprovalData,
			moduleConfig: MODULE_CONFIG,
			model: changeModel,
			canEdit: true,
			isInvalidEntity: false,
			isFormFieldsLoading: false,
			isRTL: false,
			calculateDateMenuPosition: datePosition,
			matchingWindows: null,
			currentEntity: changeModel.toJSON(),
			updateCurrentEntity: updateCurrentEntityFn,
			updateMatchingWindows: updateMatchingWindowsFn,
			maintenanceLoadFailure: noOp,
			summaryFieldCustomLabels: summaryFieldCustomLabels,
			summaryFieldDefaultLabels: summaryFieldDefaultLabels,
			summaryFieldLabels: summaryFieldDefaultLabels,
			hasStatusPageFeature: false
		});

		await this.moduleFields.fetchModuleFields.perform('change');
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:module-fields');
		this.owner.destroy('service:agents-groups');
	})

	const renderComponent = async function(customArgs = {}) {
		setProperties(getContext(), customArgs);

		await render(hbs `
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details::Summary
				@moduleConfig = {{this.moduleConfig}}
				@model = {{this.model}}
				@editPermission = {{this.canEdit}}
				@isInvalidEntity = {{this.isInvalidEntity}}
				@isFormFieldsLoading = {{this.isFormFieldsLoading}}
				@calculateDateMenuPosition = {{this.calculateDateMenuPosition}}
				@matchingWindows = {{this.matchingWindows}}
				@currentEntity = {{this.currentEntity}}
				@updateCurrentEntity = {{this.updateCurrentEntity}}
				@updateMatchingWindows = {{this.updateMatchingWindows}}
				@maintenanceLoadFailure = {{this.maintenanceLoadFailure}}
				@summaryFieldLabels = {{this.summaryFieldLabels}}
				@hasStatusPageFeature = {{this.hasStatusPageFeature}}
			/>
		`);
	}

	// Basic cases
	// 1.1 Should show all change summary fields with values
	test('Should show all change summary fields with values', async function(assert) {
		await setupEsmCase();
		await renderComponent();

		// 1. Summary container
		assert.ok(SummaryPageObject.exists, 'Summary rendered');

		// 2. Workspace Details
		const workspace = this.store.peekRecord('workspace', this.model.workspaceId);

		assert.ok(SummaryPageObject.wsLogoExists, 'Workspace Logo Rendered');
		assert.equal(SummaryPageObject.wsText, workspace.name, 'Right Workspace Name rendered');

		// 3. Status Details
		const statusField = this.moduleFields.changeFormFieldHash?.status;
		const statusHash = statusField?.choices?.find(choice => choice.id == this.model.status);

		assert.equal(SummaryPageObject.statusText, statusHash.value, 'Right status value is rendered');

		// 4. Priority Details
		const priorityField = this.moduleFields.changeFormFieldHash?.priority;
		const priorityHash = priorityField?.choices?.find(choice => choice.id == this.model.priority);
		const priorityClass = TCPR_PRIORITY_MAPPING[this.model.priority]?.class
		const priorityColorElemClasses = SummaryPageObject.priorityColorClass?.split(' ');

		assert.equal(SummaryPageObject.priorityLabelText, priorityField.label, 'Priority label rendered as per formfields');
		assert.ok(priorityColorElemClasses.includes(priorityClass), 'Priority Color rendered as per priority value');
		assert.equal(SummaryPageObject.priorityValueText, priorityHash.value, 'Right priority value rendered');

		// 5. Approval Details
		const approvalStatusElemClasses = SummaryPageObject.approvalColorClass.split(' ');
		const approvalStatusValue = this.intl.t(APPROVAL_TRANS_PATH_BY_ID[this.model.approvalStatus]);
		const approvalStatusClass = APPROVAL_KEY_BY_ID[parseInt(this.model.approvalStatus) || APPROVAL_ID_BY_KEY['not_requested']];

		assert.ok(approvalStatusElemClasses.includes(approvalStatusClass), 'Approval background class added as per the value of approval');
		assert.equal(SummaryPageObject.approvalValueText, approvalStatusValue, 'Approval value translated value rendered');

		// 6. Planned Dates Details
		const plannedStartField = this.moduleFields.changeFormFieldHash?.planned_start_date;
		const plannedEndField = this.moduleFields.changeFormFieldHash?.planned_end_date;

		assert.equal(plannedStartField.label, SummaryPageObject.plannedStartLabelText, 'Planned start date label render as same as formfields label');
		assert.ok(SummaryPageObject.plannedStartDateExists, 'Planned start date rendered');
		assert.equal(plannedEndField.label, SummaryPageObject.plannedEndLabelText, 'Planned start date label render as same as formfields label');
		assert.ok(SummaryPageObject.plannedEndDateExists, 'Planned start date rendered');

		// 7. Maintenance Window Details
		assert.ok(SummaryPageObject.maintenanceWindowExists, 'Maintenance Window Section rendered');
	});

	// Conditional Cases
	// 1.2 Should not show some fields when those details are not available
	test('Should not show some fields when those details are not available', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isSingleWsMode: true, isMultiWorkspaceMode: false });
		const changeServerData = this.server.create('change', 'withRequester', 'withoutPlannedDates', { approval_status: null });
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.wsLogoExists, 'Workspace Logo not rendered if the account is not ESM account');
		assert.notOk(SummaryPageObject.wsDetailsExists, 'Workspace details not rendered if the account is not ESM account');

		assert.notOk(SummaryPageObject.plannedStartLabelExists, 'Planned start date label not rendered');
		assert.notOk(SummaryPageObject.plannedStartDateExists, 'Planned start date does not exist');
		assert.notOk(SummaryPageObject.plannedEndLabelExists, 'Planned end date label not rendered');
		assert.notOk(SummaryPageObject.plannedEndDateExists, 'Planned end date does not exist');

		const approvalStatusValue = this.intl.t(APPROVAL_TRANS_PATH_BY_ID[APPROVAL_ID_BY_KEY['not_requested']]);
		assert.equal(SummaryPageObject.approvalValueText, approvalStatusValue, 'Should default approval status to not requested when approval_status is nullish')

		assert.notOk(SummaryPageObject.maintenanceWindowExists, 'Maintenance window does not exist');
		assert.ok(SummaryPageObject.addMaintenanceBtnExists, 'Add maintenance window btn rendered');

		const changeWithoutPlannedEnd = this.server.create('change', 'withRequester', 'asCompleted', 'withoutPlannedEndDate');
		const changeModelWithoutPlannedEnd = await this.store.findRecord('change', changeWithoutPlannedEnd.id, { include: 'requester' });

		await renderComponent({
			model: changeModelWithoutPlannedEnd,
			currentEntity: changeModelWithoutPlannedEnd.toJSON()
		});

		const priorityFieldsRendered = (SummaryPageObject.priorityLabelExists && SummaryPageObject.priorityValueExists && SummaryPageObject.priorityColorClassExists)
		assert.ok(priorityFieldsRendered, 'Summary priority is rendered even for closed change');

		assert.ok(SummaryPageObject.plannedStartLabelText, 'Summary Start date label exists');
		assert.ok(SummaryPageObject.plannedStartDateExists, 'Summary Start date exists');

		assert.notOk(SummaryPageObject.plannedEndLabelExists, 'Summary End date label does not exist');
		assert.notOk(SummaryPageObject.plannedEndDateExists, 'Summary End date does not exist');

		const noMaintenanceWindowElem = (!SummaryPageObject.maintenanceWindowExists && !SummaryPageObject.addMaintenanceBtnExists);
		assert.ok(noMaintenanceWindowElem, 'Add maintenance btn will not be shown when the change does not have maintenance window linked and is closed');
	});

	// Conditional Cases
	// 1.3.1 should show approval actions if applicable
	test('should show approval actions if applicable', async function(assert) {
		await renderComponent();

		assert.ok(SummaryPageObject.approvalActionsExist, 'Should render approval action buttons when approval is raised for logged in user');

		// Changes in Closed states will not be shown approval actions
		const oldModel = this.model;
		const completedChange = this.server.create('change', 'withRequester', 'asCompleted');
		const closedChangeModel = await this.store.findRecord('change', completedChange.id, { include: 'requester' });

		await renderComponent({
			model: closedChangeModel,
			currentEntity: closedChangeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.approvalActionsExist, 'Should not render approval action buttons when approval is raised for logged in user but the change is closed');

		// Assumed user cannot see approval actions
		stubCurrentUser({
			isAssumedUser: true
		});

		await renderComponent({
			model: oldModel,
			currentEntity: oldModel.toJSON()
		});

		assert.notOk(SummaryPageObject.approvalActionsExist, 'Should not render approval action buttons when approval is raised for logged in user but the user is an assumed identity');

		// Non actionable approvals can not show approval action buttons
		this.server.create('approval', 'asNonActionable', this.extendedApprovalData);

		await renderComponent();

		assert.notOk(SummaryPageObject.approvalActionsExist, 'Should not render approval action buttons when approval is not in requested state');
	});

	// 1.3.2 should not show approval actions if multiple pending approvals
	test('should hide approval actions if there are multiple pending approvals', async function (assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, temp_features: ['parallel_approvals'] });

		const approvals = this.server.createList('approval', 2, 'asRequested', { change_id: this.model.id, member_id: this.extendedApprovalData.member_id });
		this.store.pushPayload({ approvals });

		await renderComponent();

		assert.notOk(SummaryPageObject.approvalActionsExist, 'Should not render approval action buttons when multiple approvals are raised for logged in user');
	});

	// 1.4 Error cases
	// 1.4.1 Should show error message when approvals api load fails
	test('Should show error message when approvals api load fails', async function(assert) {
		this.server.get('/api/_/changes/:id/approvals/query-approval', {}, 403);

		const failureFlash = spyFlashMessage('danger');

		await renderComponent();

		assert.ok(failureFlash.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Should show error message when approvals api load fails');
	});

	// 1.5 special feature cases - change_fields_rename
	// 1.5.1 Should show all change summary fields with values with custom labels
	test('Should show all change summary fields with values with custom labels', async function(assert) {
		// Update renamed labels to store
		Object.keys(summaryFieldCustomLabels).forEach((fieldName) => {
			const { id } = this.store.peekAll('change-form-field').findBy('name', fieldName);
			this.store.pushPayload({ 'change-form-field': { id, label: summaryFieldCustomLabels[fieldName] } });
		});
		this.summaryFieldLabels = this.summaryFieldCustomLabels;

		await renderComponent();

		assert.equal(SummaryPageObject.priorityLabelText, summaryFieldCustomLabels.priority, 'Priority label rendered as per custom label');
		assert.equal(SummaryPageObject.plannedStartLabelText, summaryFieldCustomLabels.planned_start_date, 'Planned start date label rendered as per custom label');
		assert.equal(SummaryPageObject.plannedEndLabelText, summaryFieldCustomLabels.planned_end_date, 'Planned end date label rendered as per custom label');
		assert.equal(ChangeWindowPageObject.changeWindowTitleText, this.intl.t('fs.changes.maintenance_window.title', { change_window: summaryFieldCustomLabels.change_window }), 'Maintenance window label rendered as per custom label');

		this.owner.unregister('service:module-fields');
		this.owner.destroy('service:store');
	});

	// 1.6 special feature cases - temp-feature: sla_policy_for_change
	// 1.6.1 Should show Due by details in summary when sla policy is enabled for change and should be able to update it
	test('Should show Due by details in summary when sla policy is enabled for change and should be able to update it', async function(assert) {

		const successFlash = spyFlashMessage('success');

		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'withDueByDetails', { impact: 1, custom_fields: { custom_text: 'abcd' } });
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		set(changeModel, 'impact', 2);
		set(changeModel.customFields, 'custom_text', 'text');

		const dueByBeforeUpdate = changeModel.dueBy;

		assert.ok(SummaryPageObject.resolutionDueByExists, 'Due by info rendered');
		assert.ok(SummaryPageObject.editDueByBtnExists, 'Edit due by is rendered');

		assert.notOk(SummaryPageObject.resolutionTimeTakenExists, 'Resolution time taken is not rendered as change is not completed');
		assert.notOk(SummaryPageObject.resolutionTimeStatusExists, 'Resolution time status is not rendered as change is not completed');

		await SummaryPageObject.clickEditDueBy();
		await SummaryPageObject.setDueByToTmrw();

		await settled();

		const modelAfterUpdate = this.store.peekRecord('change', changeServerData.id);
		const dueByAfterUpdate = modelAfterUpdate?.dueBy;
		const impactAfterUpdate = modelAfterUpdate?.impact;
		const customTextAfterUpdate = modelAfterUpdate?.customFields?.custom_text;

		assert.notEqual(dueByBeforeUpdate, dueByAfterUpdate, 'Due by updated');
		assert.strictEqual(impactAfterUpdate, 2, 'Default field dirty value is retained');
		assert.strictEqual(customTextAfterUpdate, 'text', 'Custom field dirty value is retained');

		assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.changes.details.due_by_success')), 'Success message is shown when due by is updated');
	});

	// 1.6.2 Should not show Due by details in summary when sla policy is disabled for change
	test('Should not show Due by details in summary when sla policy is disabled for change', async function(assert) {
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'withDueByDetails');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.resolutionDueByExists, 'Due by info not rendered when the flag "isChangeSlaPolicyEnabled" is disabled');
	});

	// 1.6.3 Should not show Due by details in summary when the change is closed but show resolution time taken and change resolution status
	test('Should not show Due by details in summary when the change is closed but show resolution time taken and change resolution status', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'asCompleted', 'withDueByDetails');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.resolutionDueByExists, 'Due by info not rendered when the change is closed');
		assert.ok(SummaryPageObject.resolutionTimeTakenExists, 'Resolution time taken is rendered');
		assert.ok(SummaryPageObject.resolutionTimeStatusExists, 'Resolution time status info is rendered');
	});

	// 1.6.4 Should show resolution change resolution as late when change is completed after due by time
	test('Should show resolution change resolution as late when change is completed after due by time', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'asCompleted', 'withPastDue');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.equal(SummaryPageObject.resolutionTimeStatusText, `(${this.intl.t('fs.tickets.details.late')})`, 'Resolution time status is rendered as late');
	});

	// 1.6.5 Should show resolution change resolution as on time when change is completed before due by time
	test('Should show resolution change resolution as on time when change is completed before due by time', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'asCompleted', 'withDueByDetails');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.equal(SummaryPageObject.resolutionTimeStatusText, `(${this.intl.t('fs.tickets.details.on_time')})`, 'Resolution time status is rendered as on time');
	});

	// 1.6.6 Should show SLA paused info when the change is moved to status which is in SLA disabled status
	test('Should show SLA paused info when the change is moved to status which is in SLA disabled status', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });

		this.store.peekAll('change-form-field').findBy('name', 'status').choices.find(choice => choice.id == 3).sla_timer = 'off';

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'withPausedDue', { summary_status: { 'id': 3, 'name': 'Awaiting Approval' } });

		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.resolutionDueByExists, 'Due by info not rendered when the change is in SLA paused state');
		assert.ok(SummaryPageObject.slaPausedBadgeExists, 'SLA paused badge is rendered');
		assert.ok(SummaryPageObject.slaPausedTimeExists, 'SLA paused time is rendered');

		this.owner.unregister('service:module-fields');
		this.owner.destroy('service:store');
	});

	// 1.6.7 Should not show Edit due by button when user does not have edit change permission
	test('Should not show Edit due by button when user does not have edit change permission', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'withDueByDetails');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON(),
			canEdit: false
		});

		assert.notOk(SummaryPageObject.editDueByBtnExists, 'Edit due by button is not rendered');
	});

	// 1.6.8 Should not show resolution summary when the change does not have due by value
	test('Should not show resolution summary when the change does not have due by value', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.resolutionDueByExists, 'Due by info not rendered when the change does not have due by value');
	});

	// 1.6.9 Should not show time taken and resolution status when the change doesnot have due by value
	test('Should not show time taken and resolution status when the change doesnot have due by value', async function(assert) {
		stubCurrentAccount({ isAMSEnabledWorkspace: () => true, isChangeSlaPolicyEnabled: true });

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', 'asCompleted');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester,stats' });

		await renderComponent({
			model: changeModel,
			currentEntity: changeModel.toJSON()
		});

		assert.notOk(SummaryPageObject.resolutionTimeTakenExists, 'Resolution time taken is not rendered when the change does not have due by value');
		assert.notOk(SummaryPageObject.resolutionTimeStatusExists, 'Resolution time status info is not rendered when the change does not have due by value');
	});

	// 1.7 special feature cases - temp-feature: status_page_scheduled_maintenance
	// 1.7.1 Should hide maintenance window section in summary pane if hasStatusPageFeature is true
	test('Should hide maintenance window section in summary pane if hasStatusPageFeature is true', async function(assert) {

		await renderComponent({ hasStatusPageFeature: true });

		assert.notOk(SummaryPageObject.maintenanceWindowExists, 'Maintenance window section not rendered inside summary when hasStatusPageFeature is true');
	});

});
