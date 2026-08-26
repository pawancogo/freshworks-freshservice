import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, settled } from '@ember/test-helpers';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
// pages
import ChangeDetails from 'freshservice/tests/pages/components/module-changes/details/common';
import EditPageObject from 'freshservice/tests/pages/components/module-changes/details/edit-form';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-changes/details/property-form';
import ChangeQuickActions from 'freshservice/tests/pages/components/module-changes/details/change-quick-actions';
import changeWindowPageObject from 'freshservice/tests/pages/components/module-changes/details/maintenance-window';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';

// fixtures
import changeLifecycleTransition from 'freshservice/mirage/fixtures/change-lifecycle-transitions';
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';

const TEST_ACCOUNT = {
	temp_features: ['status_page_scheduled_maintenance'],
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules', 'business_rules', 'status_page'],
	isFreshidV2Account: true,
	installedApps: {
		freshrelease: true
	},
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isSingleWorkspace: true,
	isAMSEnabledWorkspace() {
		return true;
	}
};

const TEST_USER = {
	isAdmin: true,
	scoped_privileges: { 0: ['edit_problems', 'edit_changes', 'view_changes', 'view_problems', 'work_on_projects', 'manage_own_projects', 'manage_all_projects'], 1: [], 2: [], 3: [] },
	privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'edit_problems', 'edit_', 'view_changes', 'view_problems', 'create_changes', 'create_problems', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'view_projects', 'view_releases', 'edit_releases', 'create_releases', 'manage_releases'],
	language: 'en',
	preferences: { shortcuts_enabled: true },
	userData: { privileged_workspaces: { create_changes: [2] } }
}

const LIFECYCLE_FAILURE_RESP = {
	code: "violated_change_lifecycle",
	description: {
		"itil_tasks::status" : "Complete pending tasks to update status."
	},
	message: "Change lifecycle violated"
}

const TRANSITION_WITH_MAINTENANCE_WINDOW = {
	"1": [{
		"id": 129,
		"to_state": 2,
		"entry_criteria": [{
			"fields": {
					"138": {
						"name": "change_window_id",
						"value": "",
						"operator": "is_not"
					}
				}
			}]
		}]
	}

module('Integration | Component | module-changes/details/lifecycle-tests', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');

		this.server.loadFixtures('users');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agents_groups');

		this.store.pushPayload({ workspace: [this.server.create('workspace', { id: 2 })] });
	});

	hooks.afterEach(function () {
		this.store.unloadAll('change');
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-user');
	});

	async function renderComponent() {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details @model={{this.model}}/>
		`);
	}

	async function setComponentProperties(server, store, params, transition, fieldLockConfig) {
		let overrideConfig = params.overrideConfig || {};
		let traits = params.overrideConfig?.traits || [];

		let change = server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', ...traits, {
			workspace_id: 2,
			state_flow_id: params?.state_flow_id || null,
			group_id: 1,
			...overrideConfig
		});

		let lifecycle;
		let model = await store.findRecord('change', change.id, { include: 'requester,stats' });

		if (model.stateFlowId) {
			fieldLockConfig = fieldLockConfig || { 1: [{131: 'group'}], 2: [{132: 'agent'}], 3: [{136: 'department'}] }

			await server.create('change-lifecycle', 'withTransitions', 'withStateProperties', {
				change_type: 1,
				status: 3,
				name: 'Minor',
				workspace_id: 2,
				transitions: transition || changeLifecycleTransition[model.stateFlowId],
				state_properties: { field_lock_config: fieldLockConfig }
			});

			lifecycle = await store.findRecord('change-lifecycle', model.stateFlowId, {
				adapterOptions: { workspaceId: 2 }
			});
		}

		return { model, lifecycle };
	}

	async function triggerMatchingWindowAPI(server, moment) {
		const _momentInstance = moment.moment();

			server.post('/api/_/change_windows/matching_windows', () => {
				return {
					change_windows: [
						{
							'id': 1,
							'name': 'Change window 1',
							'start_time': _momentInstance.add(1, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'end_time': _momentInstance.add(10, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'locked': 0,
							'show_window': true
						},
						{
							'id': 2,
							'name': 'Change window 2',
							'start_time': _momentInstance.add(10, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'end_time': _momentInstance.add(20, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'locked': 0,
							'show_window': true
						}
					]
				};
			});
	}

	// ---- Page load cases

	// 1. Retaining status dropdown options
	test('If lifecycle is not enabled for selected change type, show all status options in status dropdown', async function(assert) {
		setProperties(this, await setComponentProperties(this.server, this.store, {})); // change - 3

		await renderComponent();

		assert.ok(PropertyFormConfig.isStatusVisible, 'Status field is visible');
		await PropertyFormConfig.clickStatusDropdown();
		assert.equal(PropertyFormConfig.statusOptionsCount, 6, 'All 6 status options are visible');
	});

	// 2. Status dropdown options filtering
	test('If lifecycle is enabled for selected change type, show possible states alone in status dropdown on page load', async function(assert) {
		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // change - 4

		await renderComponent();

		let changeTypeField = await FormUtils.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Minor', 'Change type value matches - Minor');

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Status value matches - Open');
		assert.equal(statusField.options.length, 3, 'Status options contains only possible states - 3');
	});

	// 3. Lock fields
	test('If lifecycle is enabled, disable fields configured as lock fields for the selected status on page load', async function(assert) {
		let field_lock_config = {
			1: [{131: "group"}, {173: "custom_dropdown"}, {137: "category"}, {'-4': "backout_plan"}, {'-5': "approval_status"}],
			2: [{132: "agent"}],
			3: [{136: "department"}]
		}

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, null, field_lock_config)); // change - 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.notOk(groupField.properties.editable, '[Group] field is locked for status Open');

		let categoryField = await FormUtils.getDataForField('category', true, null, true);
		assert.notOk(categoryField.properties.editable, '[Category] field is locked for status Open');

		let backoutPlanField = await FormUtils.getDataForField('category', true, null, true);
		assert.notOk(backoutPlanField.properties.editable, '[Backout Plan] field is locked for status Open');

		// Should skip MKP Enable for life cycle locked fields
		let marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		marketplaceAdapter.triggerAction('change', 'enable', {field: 'group_id'});
		await settled();

		groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.notOk(groupField.properties.editable, '[Group] field is locked for status Open and hence cannot be enabled from MKP');

		this.owner.destroy('service:marketplaceAdapter');
	});


	// ---- Status change - without updating form

	// 4. Mandating fields on status change
	test('On change status, mandatory fields configured for transitioned status should get applied and mandatory field configured for old status should get removed', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				priority: { required: true }
			}
		};

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let categoryField = await FormUtils.getDataForField('category', false, null, true);
		assert.notOk(categoryField.properties.required, '[Category] field is Optional by default');

		let customNumberField = await FormUtils.getDataForField('customFields.custom_number', false, null, true);
		assert.notOk(customNumberField.properties.required, '[Custom Number] field is Optional by default');

		// Fields mandated via field config
		let priorityField = await FormUtils.getDataForField('priority', false, null, true);
		assert.ok(priorityField.properties.required, '[Priority] field is Required by default');

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		// Status - Planning
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Planning', 'Selected status is Planning');

		categoryField = await FormUtils.getDataForField('category', false, null, true);
		assert.ok(categoryField.properties.required, '[Category] field is mandated after status changed to Planning');

		customNumberField = await FormUtils.getDataForField('customFields.custom_number', false, null, true);
		assert.ok(customNumberField.properties.required, '[Custom Number] field is mandated after status changed to Planning ');

		priorityField = await FormUtils.getDataForField('priority', false, null, true);
		assert.ok(priorityField.properties.required, '[Priority] field is still Required - not affected by lifecycle');

		// Should skip MKP Hide and Disabled for life cycle mandated fields
		let marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		marketplaceAdapter.triggerAction('change', 'disable', {field: 'customFields.custom_number'});
		await settled();

		customNumberField = await FormUtils.getDataForField('customFields.custom_number', false, null, true);
		assert.ok(customNumberField.properties.editable, '[Custom Number] field is mandated after status changed to Planning and hence cannot be disabled from MKP');

		marketplaceAdapter.triggerAction('change', 'hide', {field: 'category'});
		await settled();

		assert.ok(PropertyFormConfig.isCategoryVisible, '[Category] field is mandated after status changed to Planning and hence cannot be hidden from MKP');

		// Lifecycle + MKP cases ends

		// Should skip MKP Hide and Disabled for life cycle mandated fields
		marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		marketplaceAdapter.triggerAction('change', 'disable', {field: 'customFields.custom_number'});
		await settled();

		customNumberField = await FormUtils.getDataForField('customFields.custom_number', false, null, true);
		assert.ok(customNumberField.properties.editable, '[Custom Number] field is mandated after status changed to Planning and hence cannot be disabled from MKP');

		marketplaceAdapter.triggerAction('change', 'hide', {field: 'category'});
		await settled();

		assert.ok(PropertyFormConfig.isCategoryVisible, '[Category] field is mandated after status changed to Planning and hence cannot be hidden from MKP');

		// Lifecycle + MKP cases ends

		// Set status value as Awaiting Approval
		await FormUtils.selectSingle('status', 2);  //option 2 is index for Awaiting Approval

		// Status - Awaiting Approval
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Awaiting Approval', 'Selected status is Awaiting Approval');

		categoryField = await FormUtils.getDataForField('category', false, null, true);
		assert.notOk(categoryField.properties.required, '[Category] field is non mandated after status changed to Awaiting Approval');

		customNumberField = await FormUtils.getDataForField('customFields.custom_number', false, null, true);
		assert.notOk(customNumberField.properties.required, '[Custom Number] field is non mandated after status changed to Awaiting Approval');

		let customParaField = await FormUtils.getDataForField('customFields.custom_paragraph', false, null, true);
		assert.ok(customParaField.properties.required, '[Custom Para] is mandated after status changed to Awaiting Approval')

		priorityField = await FormUtils.getDataForField('priority', false, null, true);
		assert.ok(priorityField.properties.required, '[Priority] field is still Required - not affected by lifecycle');

		this.owner.destroy('service:marketplaceAdapter');
	});

	// ---- Status update - with form update

	// 5. Status dropdown options filtering
	test('On changing status value and updating, transition for updated status should get populated in status dropdown', async function(assert) {
		setProperties(this, await setComponentProperties(this.server, this.store, {
			state_flow_id: 1,
			overrideConfig: {
				category: 'Hardware',
				sub_category: 'Computer',
				item_category: 'Mac'
			}
		}, null, {})); // 4

		await renderComponent();

		// Before status field update
		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Status value matches - Open');
		assert.equal(statusField.options.length, 3, 'Status options contains only possible states - 3');

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		// update property fields
		await PropertyFormConfig.update();

		assert.notOk(PropertyFormConfig.hasErrorField, 'No Errors in the form');

		// After form update
		statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Status value matches - Planning');
		assert.equal(statusField.options.length, 2, 'Status options contains only possible states - 2');
	});

	// 6. Unmandate fields
	test('On changing status, field mandated while transitioning to new status should be unmandated after form update', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				priority: { required: true }
			}
		};

		setProperties(this, await setComponentProperties(this.server, this.store, {
			state_flow_id: 1,
			overrideConfig: {
				custom_fields: {
					custom_paragraph: 'test',
					custom_text: 'test',
					custom_checkbox: true
				}
			}
		})); // 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let priorityField = await FormUtils.getDataForField('priority', false, null, true);
		assert.ok(priorityField.properties.required, 'Required by default - Set required via field manager');

		await FormUtils.selectSingle('status', '2');  // Awaiting Approval

		// Status - Awaiting Approval
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Awaiting Approval', 'Selected status is Awaiting Approval');

		let customParaField = await FormUtils.getDataForField('customFields.custom_paragraph', false, null, true);
		assert.ok(customParaField.properties.required, '[Custom Para] is mandated after status changed to Awaiting Approval');

		priorityField = await FormUtils.getDataForField('priority', false, null, true);
		assert.ok(priorityField.properties.required, '[Priority] field is still Required - not affected by lifecycle');

		// Set mandatory field value
		await FormUtils.selectSingle('departmentId', '1');

		// Property form update
		await PropertyFormConfig.update();

		// Status - Awaiting Approval
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Awaiting Approval', 'Selected status is Awaiting Approval');

		customParaField = await FormUtils.getDataForField('customFields.custom_paragraph', false, null, true);
		assert.notOk(customParaField.properties.required, '[Custom Para] is unmandated after property form update');

		priorityField = await FormUtils.getDataForField('priority', false, null, true);
		assert.ok(priorityField.properties.required, '[Priority] field is still Required - not affected by lifecycle');

	});

	// 7. Lock fields
	test('On changing status and updating, lock fields configured for old status should be enabled and lock fields configured for new status should be disabled after form update', async function(assert) {
		setProperties(this, await setComponentProperties(this.server, this.store, {
			state_flow_id: 1,
			overrideConfig: {
				category: 'Hardware',
				sub_category: 'Computer',
				item_category: 'Mac'
			}
		})); // 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.notOk(groupField.properties.editable, '[Group] field is locked for status Open');

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		// update property fields
		await PropertyFormConfig.update();

		// Status - Planning
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Planning', 'Selected status is Planning');

		groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.ok(groupField.properties.editable, '[Group] field is enabled for status Planning');

		let agentField = await FormUtils.getDataForField('responderId', true, null, true);
		assert.notOk(agentField.properties.editable, '[Agent] field is locked for status Planning');
	});


	// 8. change type - new change type without lifecycle
	test('On selecting a change type which has lifecycle disabled, on form update status dropdown should contain all status options', async function(assert){
		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		// Change type - Minor
		let changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Minor', 'Selected change type is Minor');

		// Set status value as Emergency
		await FormUtils.selectSingle('changeType', 3);

		// Change type - Emergency
		changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Emergency', 'Selected change type is Emergency');

		// update property fields
		await PropertyFormConfig.update();

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.options.length, 6, 'All 6 status options are visible');
	});


	// 9. change type  - new change type with lifecycle
	test('On selecting a change type which has lifecycle disabled, on form update status dropdown should only contain possible states', async function(assert) {
		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		// Change type - Minor
		let changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Minor', 'Selected change type is Minor');

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.options.length, 3, 'Status options contains only possible states - 3');

		// Set change type as Emergency
		await FormUtils.selectSingle('changeType', 3);

		// Change type - Emergency
		changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Emergency', 'Selected change type is Emergency');

		// update property fields
		await PropertyFormConfig.update();

		statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.options.length, 6, 'All 6 status options are visible');

		// Set change type as Minor
		await FormUtils.selectSingle('changeType', 0);

		// Change type - Minor
		changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Minor', 'Selected change type is Minor');

		// update property fields
		await PropertyFormConfig.update();

		statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.options.length, 3, 'Status options contains only possible states - 3');
	});

	// 10. If field name sent is not present in form schema, that field should be skipped
	test('Trying to mandate or disable invalid field', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true
		};

		let field_lock_config = {
			1: [{131: "group"}, {173: "custom_dropdown"}],
			2: [{132: "agent"}],
			3: [{136: "department"}]
		}

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, changeLifecycleTransition[2], field_lock_config)); // 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.notOk(groupField.properties.editable, '[Group] field is locked for status Open');

		let customDDField = await FormUtils.getDataForField('customFields.custom_dropdown', true, null, true);
		assert.ok(customDDField.properties.editable, '[customDDField] field is not locked for status Open since name present in lock config is not correct');

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		// Status - Planning
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Planning', 'Status is updated to Planning');

		let customNumberField = await FormUtils.getDataForField('customFields.custom_number', false, null, true);
		assert.notOk(customNumberField.properties.required, '[Custom Number] field is non mandated since name present in mandatory config is not correct');

	});

	// 11. If lifecycle is violated, property update should throw error
	test('Show error toaster if property update fails in backend due to lifecycle validation', async function(assert) {
		let dangerFlash = spyFlashMessage('danger');

		this.server.put('/api/_/changes/:id',{ errors: [LIFECYCLE_FAILURE_RESP] }, 400);

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		// update property fields
		await PropertyFormConfig.update();

		assert.ok(dangerFlash.called, 'Unable to update status and submit because change lifecycle is violated');
	});

	// 12.
	test('API should throw error toaster if lifecycle API returns 500', async function(assert) {
		let dangerFlash = spyFlashMessage('danger');

		this.server.get('/api/_/ws/:workspace_id/change-management/matching-lifecycle-info', {}, 500);

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		// Change type - Minor
		let changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Minor', 'Selected change type is Minor');

		// Set change type as Emergency
		await FormUtils.selectSingle('changeType', 3);

		changeTypeField = await FormUtils.getDataForField('changeType', true, null, true);
		assert.equal(changeTypeField.selected, 'Emergency', 'Change type changed to Emergency');

		assert.ok(dangerFlash.called, 'Fetch lifecycle data failed on change type value update');
	});

	// 13.
	test('If property form is submitted without change type, error toaster should be thrown', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		let dangerFlash = spyFlashMessage('danger');

		setProperties(this, await setComponentProperties(this.server, this.store, {})); // 3

		await renderComponent();

		// Set status value as Planning
		await FormUtils.selectSingle('changeType', 0);  //option 0 is index for Empty

		// Field mandatory fields
		await PropertyFormConfig.fillCustomText('test field');
		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		await PropertyFormConfig.toggleCustomCheckBox();

		// update property fields
		await PropertyFormConfig.update();

		assert.ok(dangerFlash.called, 'Unable to update change as change type is empty');
	});

	// ---- Edit sidemodal - lifecycle cases

	// 14.
	test('If lifecycle is not enabled for current change type, fields configured as mandatory in field manager alone should get applied in edit side modal', async function(assert) {
		this.server.fieldsConfig = {
			overrideFieldConfig: {
				subject: { required: true },
				description: { required: true }
			}
		}

		setProperties(this, await setComponentProperties(this.server, this.store, {})); // 3

		await renderComponent();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);

		assert.ok(EditPageObject.isSubjectMandatory, 'Subject field should be displayed as mandatory as configured in field manager');
		assert.ok(EditPageObject.isRequesterMandatory, 'Requester field should be displayed as mandatory as configured in field manager');
		assert.notOk(EditPageObject.isDepartmentMandatory, 'Department field should not be displayed as mandatory as configured in field manager');
		assert.ok(EditPageObject.isDescriptionMandatory, 'Description field should be displayed as mandatory as configured in field manager');
	});

	// 15.
	test('If lifecycle is enabled for current change type, disable fields configured as lock field in edit form for the saved status', async function(assert) {
		let field_lock_config = {
			1: [{136: "department"}],
			2: [{132: "agent"}],
			3: [{131: "group"}]
		}

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, null, field_lock_config)); // 4

		await renderComponent();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);

		assert.ok(EditPageObject.isDepartmentDisabled, 'Department is disabled by lifecycle');

	});

	// 16.
	test('Lifecycle configured for old saved change type should be applied until type change is submitted', async function(assert) {
		let field_lock_config = {
			1: [{136: "department"}],
			2: [{132: "agent"}],
			3: [{131: "group"}]
		}

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, null, field_lock_config)); // 4

		await renderComponent();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);
		assert.ok(EditPageObject.isDepartmentDisabled, 'Department is disabled by lifecycle');
		await EditPageObject.triggerCancel();

		// Set change type value as Emergency - emergency type doesn't have lifecycle enabled
		await FormUtils.selectSingle('changeType', 3);

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(EditPageObject.isDepartmentDisabled, 'Department is disabled by Minor lifecycle even after type changed to emergency');
		await EditPageObject.triggerCancel();

		// update property fields
		await PropertyFormConfig.update();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.notOk(EditPageObject.isDepartmentDisabled, 'Department is not disabled by lifecycle');
	});

	// 17.
	test('Fields mandated for status transition should get applied in edit form fields on every status change', async function(assert) {
		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);

		assert.notOk(EditPageObject.isDeptInEditFormMandatory, 'Department field is not mandatory');

		await EditPageObject.triggerCancel();

		// Set status value as Awaiting Approval
		await FormUtils.selectSingle('status', 2);  //option 2 is index for Awaiting Approval

		await ChangeQuickActions.quickActions.clickEditBtn();

		assert.ok(EditPageObject.isDeptInEditFormMandatory, 'Department field is mandatory for Awaiting Approval');

		await EditPageObject.triggerCancel();

		// Set status value as Pending
		await FormUtils.selectSingle('status', 1);  //option 2 is index for Pending

		await ChangeQuickActions.quickActions.clickEditBtn();

		assert.notOk(EditPageObject.isDeptInEditFormMandatory, 'Department field is non mandatory for Planning');
	});

	// 18
	test('If description is disabled by CLC, attachments in description component shouldnt have delete and download button', async function(assert) {
		let field_lock_config = {
			1: [{133: "description"}]
		};

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, null, field_lock_config)); // 4

		await renderComponent();

		assert.notOk(ChangeDetails.isAttachmentDeleteBtnVisible, 'Attachments delete button is not visible');
		assert.notOk(ChangeDetails.isAttachmentDownloadBtnVisible, 'Attachments download button is not visible');

	});

	// 19
	test('If description is disabled by CLC, in edit side modal, Attach files button should be hidden and existing attachment shouldnt have delete and download button', async function(assert) {
		let field_lock_config = {
			1: [{133: "description"}]
		};

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, null, field_lock_config)); // 4

		await renderComponent();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);

		// assert.ok(EditPageObject.isDescriptionDisabled, 'Description is disabled by lifecycle');
		assert.ok(EditPageObject.isAttachmentBtnDisabled, 'Attach files button is disabled by lifecycle');

		assert.notOk(EditPageObject.isAttachmentDeleteVisible, 'Attachments delete button is not visible');
	});

	// 20
	test('Mandate Add maintenance window for status transition and disable after property update as per CLC', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(this.server, this.moment);

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, TRANSITION_WITH_MAINTENANCE_WINDOW, null)); // 4

		await renderComponent();

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Status is Open');

		assert.notOk(changeWindowPageObject.isScheduleMaintenanceWindowRequired, 'Maintenance window is not required for status - Open')

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Status is Planning');

		assert.ok(changeWindowPageObject.isScheduleMaintenanceWindowRequired, 'Maintenance window is mandated for status - Planning');

		// Set status value as Open - Reversal
		await FormUtils.selectSingle('status', 0);  //option 0 is index for Open

		statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Status is Open');

		assert.notOk(changeWindowPageObject.isScheduleMaintenanceWindowRequired, 'Maintenance window is un-mandated for status - Open');
	});

	// 21
	test('Disable maintenance window after property update with status change', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(this.server, this.moment);

		let field_lock_config = {
			2: [{ 134: 'change_window' }]
		};

		setProperties(this, await setComponentProperties(this.server, this.store, {
			state_flow_id: 1,
			overrideConfig: {
				category: 'Hardware',
				sub_category: 'Computer',
				item_category: 'Mac'
			}
		}, null, field_lock_config)); // 4

		await renderComponent();

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Status is Planning');

		// update property fields
		await PropertyFormConfig.update();

		assert.ok(changeWindowPageObject.addMaintenanceWindowBtnDisabled, '[BR] Add maintenance window button is disabled after status update');
	})

	// 22
	test('Mandate Edit and Remove maintenance window actions for status transition and disable after property update as per CLC', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(this.server, this.moment);

		let field_lock_config = {
			2: [{ 134: 'change_window' }]
		}

		setProperties(this, await setComponentProperties(this.server, this.store, {
			state_flow_id: 1,
			overrideConfig: {
				traits: ['withMaintenanceWindow']
			}
		}, TRANSITION_WITH_MAINTENANCE_WINDOW, field_lock_config, true));

		await renderComponent();

		// Set status value as Planning
		await FormUtils.selectSingle('status', '1');  // Planning

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Status is Planning');

		assert.ok(changeWindowPageObject.isScheduleMaintenanceWindowRequired, 'Maintenance window is mandated for status - Planning');

		// update property fields
		await PropertyFormConfig.update();

		assert.notOk(changeWindowPageObject.isScheduleMaintenanceWindowRequired, 'Maintenance window is un mandated after status update');

		assert.ok(changeWindowPageObject.removeMaintenanceWindowBtnDisabled, '[BR] Disassociate button is disabled via BR');
		assert.ok(changeWindowPageObject.editMaintenanceWindowBtnDisabled, '[BR] Edit button is disabled via BR');
	});

	// 23
	test('If any status present in change types lifecycle is deleted from field manager for change type selected,change should redirect to list page after change type update', async function(assert) {
		let sinon = getSinonContext();
		let dangerFlash = spyFlashMessage("danger");

		this.router = this.owner.lookup('service:router');
		sinon.stub(this.router, 'transitionTo');

		this.server.fieldsConfig = {
			overrideFieldConfig: {
				status: { choices: [{ id: 2, value: 'Planning' }, { id: 6, value: 'Closed' }] }
			}
		}

		await this.server.create('change-lifecycle', 'withTransitions', {
			name: 'Minor',
			status: 3,
			workspace_id: 2,
			change_type: 1,
			state_list: [
				{id: 2, value: 'Planning'},
				{id: 1, value: null}, // If a status used in CLC configuration is deleted from fields manager, CLC api responds with null for the deleted status
				{id: 6, value: 'Closed'}
			],
			transitions: changeLifecycleTransition[1]
		});

		let change = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow', {
			change_type: 1,
			workspace_id: 2,
			state_flow_id: 1
		});

		this.model = await this.store.findRecord('change', change.id, { include: 'requester,stats' });

		await renderComponent();

		await FormUtils.selectSingle('changeType', 1);

		// update property fields
		await PropertyFormConfig.update();

		assert.ok(dangerFlash.calledWith(this.intl.t('fs.changes.errors.deleted_status_in_lifecycle')));
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(
			this.router.transitionTo.calledWithMatch('changes.view',),
			'Redirected to the ember change list page, as expected, due to the absence of expected change type'
		);
	});

	// 24
	test('Load change with status that does not contain transition', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(this.server, this.moment);

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1, overrideConfig: { state_traversal: [], status: 4 } }, null, null, true));

		await renderComponent();

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Pending Release', 'Status is Pending Release');
		assert.equal(statusField.options.length, 1, 'Status options contains only possible states - 1, since there is no transition for Pending Release');
	});

	// 25
	test('Execute return statement is field to be mandated is empty', async function(assert) {
		this.changeService = this.owner.lookup('service:changes');

		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 }, TRANSITION_WITH_MAINTENANCE_WINDOW, null, true)); // 4

		await renderComponent();

		let statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Status value matches - Open');

		this.changeService.maintenanceWindowField = [];

		// Set status value as Planning
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		statusField = await FormUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Status value matches - Planning');
	})

	// 26
	test('[AAR]: On changing status via autorefresh, lock fields configured for old status should be enabled and lock fields configured for new status should be disabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4
		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.notOk(groupField.properties.editable, '[Group] field is locked for status Open');

		const rtsSetup = this.owner.factoryFor('service:sockets.tcpr-details-rts-setup');
		const rtsService = rtsSetup.create();

		//changing the status to 'Planning' via Autorefresh
		rtsService.rtsHandler.setContext('change', 1);
		rtsService.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS.change_status_user_update);
		await settled();

		statusField = await FormUtils.getDataForField('status', true, null, true);
		groupField = await FormUtils.getDataForField('groupId', true, null, true);
		assert.ok(groupField.properties.editable, '[Group] field is enabled for status Planning');
	});

	// 27
	test('[AAR]: On change status via AAR, mandatory fields configured for transitioned status should get removed', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		setProperties(this, await setComponentProperties(this.server, this.store, { state_flow_id: 1 })); // 4

		await renderComponent();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		let categoryField = await FormUtils.getDataForField('category', false, null, true);
		assert.notOk(categoryField.properties.required, '[Category] field is Optional by default');

		// Set status value as Planning in draft
		await FormUtils.selectSingle('status', 1);  //option 1 is index for Planning

		// Status - Planning
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Planning', 'Selected status is Planning');

		categoryField = await FormUtils.getDataForField('category', false, null, true);
		assert.ok(categoryField.properties.required, '[Category] field is mandated after status changed to Planning');

		const rtsSetup = this.owner.factoryFor('service:sockets.tcpr-details-rts-setup');
		const rtsService = rtsSetup.create();

		//changing the status to 'Planning' via Autorefresh
		rtsService.rtsHandler.setContext('change', 1);
		rtsService.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS.change_status_user_update);
		await settled();

		categoryField = await FormUtils.getDataForField('category', false, null, true);
		assert.notOk(categoryField.properties.required, '[Category] field is not mandated after status changed to Planning');
	})

});
