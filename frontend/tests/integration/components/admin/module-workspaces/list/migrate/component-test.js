import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Migrate from 'freshservice/tests/pages/components/admin/module-workspaces/migrate';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { CONDITIONS_IN_REDIS_CACHE_TASKS, CONDITIONS_IN_REDIS_CACHE_TICKETS } from '../../../../../../acceptance/module-workspaces/cache-data';

module('Integration | Component | module-workspaces/migrate', function (hooks) {
	const MIGRATION_MAPPINGS = [
		{
			id: 4,
			created_at: '2024-04-16T12:57:52.236Z',
			updated_at: '2024-04-16T12:57:52.236Z',
			source_workspace_id: 2,
			target_workspace_id: 12,
			group_mappings: [
				{
					source_group_id: 24,
					target_group_id: 13,
				},
			],
		},
		{
			id: 5,
			created_at: '2024-04-16T12:57:52.236Z',
			updated_at: '2024-04-16T12:57:52.236Z',
			source_workspace_id: 2,
			target_workspace_id: 23,
			group_mappings: [
				{
					source_group_id: 24,
					target_group_id: 13,
				},
			],
		}
	]
	const ESM_TEST_USER = {
		isAdmin: true,
		isPlayGod: true,
		scopes: [],
		privileges: ['admin_tasks', 'manage_workspace'],
		userData: {
			privileged_workspaces: { view_admin: [8, 11, 9, 12, 2, 23, 30] }
		}
	};
	const ESM_TEST_ACCOUNT = {
		features: [],
		temp_features: ['ws_data_migration', 'esm_enhancements', 'ws_configs_migration'],
		is_single_ws_mode: false,
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 1
	};

	const DELETED_FIELD_VALIDATION = {
		"description": "Validation failed",
		"errors": [
			{
				"field": "base",
				"message": "{\"error\":\"One or more fields have been deleted. Review the condition.\",\"fields_deleted\":[\"ticket_type\"]}",
				"code": "invalid_value"
			}
		]
	};

	const CONDITIONS_VALIDATION_ERROR = {
		"description": "Validation failed",
		"errors": [
			{
				"field": "conditions",
				"message": "Conditions length should not exceed 2000 characters"
			}
		]
	};

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		await this.store.unloadAll('workspace');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');
		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');

		let ws = {
			id: 2,
			name: 'IT workspace test',
			description: 'Best for managing IT related issues and service requests',
			primary: true,
			state: 'active',
			"preferences": {
				"logo_id": 1
			},
			"template_type": "it",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
		};
		await this.store.pushPayload({ 'workspaces': [ws, ...workspaceListData.workspaces] });
	});

	hooks.after(async function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::ModuleWorkspaces::Migrate />`);
	}

	test('Should render migrate page', async function (assert) {
		await renderComponent();

		assert.equal(Migrate.title, this.intl.t('fs.workspaces.migrate.move_items_label'), 'Move tickets title is displayed');
		assert.equal(Migrate.tabs.length, 3, 'Three tabs are displayed');
		assert.equal(Migrate.tabs.objectAt(0).title, this.intl.t('fs.workspaces.migrate.tabs.map_agent_groups'), 'Map Agent Groups tab is displayed');
		assert.equal(Migrate.tabs.objectAt(1).title, this.intl.t('fs.workspaces.migrate.tabs.set_conditions'), 'Set Conditions tab is displayed');
		assert.equal(Migrate.tabs.objectAt(2).title, this.intl.t('fs.workspaces.migrate.tabs.moved_tickets_history'), 'History tab is displayed');

		assert.true(Migrate.isSidebarVisible, 'Sidebar is visible');
		assert.equal(Migrate.sideBarHeading, this.intl.t('fs.common.key_points'), 'Sidebar heading is displayed');
		assert.equal(Migrate.sidebarPoints.length, 5, 'Five sidebar points are displayed');
		const points = [
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point1'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point2'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point3'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point4'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point5')
		];
		assert.equal(Migrate.sidebarPoints.objectAt(0).point, points[0], 'First sidebar point is displayed');
		assert.equal(Migrate.sidebarPoints.objectAt(1).point, points[1], 'Second sidebar point is displayed');
		assert.equal(Migrate.sidebarPoints.objectAt(2).point, points[2], 'Third sidebar point is displayed');
		assert.equal(Migrate.sidebarPoints.objectAt(3).point, points[3], 'Fourth sidebar point is displayed');
		assert.equal(Migrate.sidebarPoints.objectAt(4).point, points[4], 'Fifth sidebar point is displayed');
	});

	test('Should be able to switch between tabs', async function (assert) {
		await renderComponent();

		assert.true(Migrate.tabs.objectAt(0).isActive, 'Map Agent Groups tab is active');

		await Migrate.tabs.objectAt(1).click();
		assert.true(Migrate.tabs.objectAt(1).isActive, 'Move Tickets and Tasks tab is active');

		await Migrate.tabs.objectAt(2).click();
		assert.true(Migrate.tabs.objectAt(2).isActive, 'Log tab is active');
	});

	test('should open and close add mapping modal', async function (assert) {
		await renderComponent();

		await Migrate.clickAddMapping();

		assert.true(Migrate.addMappingModalVisible, 'Add Mapping modal is visible');
		assert.equal(Migrate.addMappingModal.title,
			this.intl.t('fs.common.add_mapping'), 'Add mapping title is displayed');

		assert.equal(Migrate.addMappingModal.subheading,
			this.intl.t('fs.workspaces.migrate.map_workspaces'), 'Add mapping subheading is displayed');

		await Migrate.addMappingModal.clickCancelMapping();
		assert.false(Migrate.addMappingModalVisible, 'Add Mapping modal is not visible');
	});

	// these tests are passing individually but failing in job due to partitioning run, skipping for now
	skip('move tickets flow', async function (assert) {
		assert.expect(26);
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: MIGRATION_MAPPINGS,
		}));
		await renderComponent();
		await Migrate.clickProceed();

		assert.true(Migrate.isClickApplyDisabled, 'Apply button is disabled by default');
		assert.true(Migrate.isAddConditionBtnDisabled, 'Add condition button is disabled by default');
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		assert.false(Migrate.isAddConditionBtnDisabled, 'Add condition button is enabled after selecting target workspace');

		await Migrate.clickAddCondition();
		await FormFields.clickOn('Type');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.is:()');
		await FormFields.clickOn('Incident');

		// cover delete a row
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Group');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.includes:()');
		await FormFields.autocompleteSelectMultipleByText('field_1', 'Team', 'Team');

		await Migrate.conditionRules.objectAt(1).clickRemoveCondition();

		// Add group condition again
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Group');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.includes:()');
		await FormFields.autocompleteSelectMultipleByText('field_1', 'Team', 'Team');

		assert.false(Migrate.isClickApplyDisabled, 'Apply button is enabled after adding condition');

		// saves temporary state in redis cache
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		// test if proceed stays disabled if count is 0
		this.server.get('/api/_/tickets', () => ({
			count: 0,
			tickets: [],
		}));

		await Migrate.clickApplyFilter();
		assert.equal(Migrate.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tickets')
		})}: ${0}`, '0 tickets message is displayed');
		assert.true(Migrate.isSetConditionsProceedDisabled, 'Proceed button is disabled when no tickets are found');

		this.server.get('/api/_/tickets', () => ({
			count: 8,
			tickets: [],
		}));

		await Migrate.clickApplyFilter();
		assert.equal(Migrate.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tickets')
		})}: ${8}`, '8 tickets message is displayed');
		assert.false(Migrate.isSetConditionsProceedDisabled, 'Proceed button is enabled when tickets are found');

		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));

		await Migrate.clickSetConditionsProceed();

		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.equal(Migrate.fieldsNotPresentTitle, this.intl.t('fs.workspaces.migrate.field_not_present.title'), 'Fields not present title is displayed');
		assert.equal(Migrate.ticketFieldsValidationPanelTitle, this.intl.t('fs.workspaces.migrate.ticket_fields'), 'Ticket fields title is displayed');
		assert.equal(Migrate.serviceItemValidationPanelTitle, this.intl.t('fs.workspaces.migrate.service_item_fields'), 'Service item fields title is displayed');
		assert.equal(Migrate.impactAlertTitle, this.intl.t('fs.workspaces.migrate.impact_on_associations'), 'Impact alert title is displayed');
		assert.equal(Migrate.impactAlertBody, this.intl.t('fs.workspaces.migrate.impact_on_association_description', { to: "Legal Admin", type: "Request" }), 'Impact alert body is displayed');

		await Migrate.clickFieldsMissingModalProceed();
		assert.equal(Migrate.confirmMigrationModalTitle, this.intl.t('fs.common.confirm_move'), 'Confirm migration modal title is displayed');

		await Migrate.clickConfirmMigrationModalBack();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.equal(Migrate.fieldsNotPresentTitle, this.intl.t('fs.workspaces.migrate.field_not_present.title'), 'Fields not present title is displayed');
		assert.equal(Migrate.ticketFieldsValidationPanelTitle, this.intl.t('fs.workspaces.migrate.ticket_fields'), 'Ticket fields title is displayed');
		assert.equal(Migrate.serviceItemValidationPanelTitle, this.intl.t('fs.workspaces.migrate.service_item_fields'), 'Service item fields title is displayed');
		assert.equal(Migrate.impactAlertTitle, this.intl.t('fs.workspaces.migrate.impact_on_associations'), 'Impact alert title is displayed');
		assert.equal(Migrate.impactAlertBody, this.intl.t('fs.workspaces.migrate.impact_on_association_description', { to: "Legal Admin", type: "Request" }), 'Impact alert body is displayed');

		await Migrate.clickFieldsMissingModalProceed();
		assert.equal(Migrate.confirmMigrationModalTitle, this.intl.t('fs.common.confirm_move'), 'Confirm migration modal title is displayed');

		// simulate 202 accepted
		this.server.post('/api/_/workspaces/data-migration', {}, 202);
		this.server.get('/api/_/workspaces/data-migration/status', () => ({
			"status": 2,
			"progress_percentage": 50,
			"target_workspace": "Legal Admin",
		}));

		await Migrate.clickConfirmMigrationModalProceed();

		assert.false(Migrate.isTabsVisible, 'Tabs are not visible when movement is in progress');
		assert.true(Migrate.isStatusPageContainerVisible, 'Status page container is visible')
		assert.equal(Migrate.statusPageHeading, this.intl.t('fs.workspaces.migrate.status_tab.tickets.header.in_progress'), 'Status page heading is displayed');
		assert.equal(Migrate.statusPageInfoMsg, this.intl.t('fs.workspaces.migrate.status_tab.tickets.body.in_progress', {
			destination: 'Legal Admin'
		}), 'Status page info message is displayed');
	});

	test('should show missing fields warning - move tickets', async function (assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: MIGRATION_MAPPINGS,
		}));
		// saves temporary state in redis cache
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));
		this.server.get('/api/_/tickets', () => ({
			count: 8,
			tickets: [],
		}));
		await renderComponent();
		await Migrate.tabs.objectAt(1).click();


		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();

		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.equal(Migrate.fieldsNotPresentTitle, this.intl.t('fs.workspaces.migrate.field_not_present.title'), 'Fields not present title is displayed');
		assert.equal(Migrate.ticketFieldsValidationPanelTitle, this.intl.t('fs.workspaces.migrate.ticket_fields'), 'Ticket fields title is displayed');
		assert.equal(Migrate.serviceItemValidationPanelTitle, this.intl.t('fs.workspaces.migrate.service_item_fields'), 'Service item fields title is displayed');
		assert.equal(Migrate.impactAlertTitle, this.intl.t('fs.workspaces.migrate.impact_on_associations'), 'Impact alert title is displayed');
		assert.equal(Migrate.impactAlertBody, this.intl.t('fs.workspaces.migrate.impact_on_association_description', { to: "Legal Admin", type: "Request" }), 'Impact alert body is displayed');

		await Migrate.clickFieldsMissingModalCancel();

		await Migrate.clickSetConditionsProceed();

		await Migrate.clickFieldsMissingModalProceed();
		assert.equal(Migrate.confirmMigrationModalTitle, this.intl.t('fs.common.confirm_move'), 'Confirm migration modal title is displayed');

		await Migrate.clickConfirmMigrationModalBack();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.equal(Migrate.fieldsNotPresentTitle, this.intl.t('fs.workspaces.migrate.field_not_present.title'), 'Fields not present title is displayed');
		assert.equal(Migrate.ticketFieldsValidationPanelTitle, this.intl.t('fs.workspaces.migrate.ticket_fields'), 'Ticket fields title is displayed');
		assert.equal(Migrate.serviceItemValidationPanelTitle, this.intl.t('fs.workspaces.migrate.service_item_fields'), 'Service item fields title is displayed');
		assert.equal(Migrate.impactAlertTitle, this.intl.t('fs.workspaces.migrate.impact_on_associations'), 'Impact alert title is displayed');
		assert.equal(Migrate.impactAlertBody, this.intl.t('fs.workspaces.migrate.impact_on_association_description', { to: "Legal Admin", type: "Request" }), 'Impact alert body is displayed');

		await Migrate.clickFieldsMissingModalProceed();
		assert.equal(Migrate.confirmMigrationModalTitle, this.intl.t('fs.common.confirm_move'), 'Confirm migration modal title is displayed');

		// simulate 202 accepted
		this.server.post('/api/_/workspaces/data-migration', {}, 202);
		this.server.get('/api/_/workspaces/data-migration/status', () => ({
			"status": 2,
			"progress_percentage": 50,
			"target_workspace": "Legal Admin",
		}));

		await Migrate.clickConfirmMigrationModalProceed();

		assert.false(Migrate.isTabsVisible, 'Tabs are not visible when movement is in progress');
		assert.true(Migrate.isStatusPageContainerVisible, 'Status page container is visible')
		assert.equal(Migrate.statusPageHeading, this.intl.t('fs.workspaces.migrate.status_tab.tickets.header.in_progress'), 'Status page heading is displayed');
		assert.equal(Migrate.statusPageInfoMsg, this.intl.t('fs.workspaces.migrate.status_tab.tickets.body.in_progress', {
			destination: 'Legal Admin'
		}), 'Status page info message is displayed');
	});

	skip('move tasks flow', async function (assert) {
		assert.expect(11);
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: MIGRATION_MAPPINGS,
		}));

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		assert.equal(Migrate.moveItemTypeRadios.objectAt(0).label, this.intl.t('fs.workspaces.migrate.final_migration_confirmation.initiate_migration'), 'Move Tickets is displayed');
		assert.equal(Migrate.moveItemTypeRadios.objectAt(1).label, this.intl.t('fs.workspaces.migrate.move_tasks.heading'), 'Move Tasks is displayed');

		assert.true(Migrate.moveItemTypeRadios.objectAt(0).isSelected, 'Move Tickets is selected by default');
		assert.false(Migrate.moveItemTypeRadios.objectAt(1).isSelected, 'Move Tasks is not selected by default');

		// click on Task migration
		await Migrate.moveItemTypeRadios.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');

		await Migrate.clickAddCondition();

		await FormFields.clickOn('Agent');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.autocompleteSelectMultipleByText('field_0', 'Support', 'Support');

		await Migrate.clickAddCondition();
		await FormFields.clickOn('Status');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.clickOn('Completed');

		this.server.post('/api/_/workspaces/data-migration/task/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tasks', () => ({
			count: 8,
			tickets: [],
		}));

		await Migrate.clickApplyFilter();

		await Migrate.clickSetConditionsProceed();

		assert.true(Migrate.moveTaskModalVisible, 'Move Tasks modal is visible');
		assert.equal(Migrate.moveTaskModalTitle, this.intl.t('fs.common.confirm_move'), 'Move Tasks Title is displayed');
		assert.equal(Migrate.moveTaskModalTextContainer, [
			this.intl.t('fs.workspaces.migrate.move_tasks.points.point1', {
				workspace_name: 'Legal Admin'
			}),
			this.intl.t('fs.workspaces.migrate.move_tasks.points.point2', {
				workspace_name: 'Legal Admin'
			}),
			this.intl.t('fs.workspaces.migrate.move_tasks.points.point3'),
			this.intl.t('fs.workspaces.migrate.move_tasks.points.point3_subpoints.point1'),
			this.intl.t('fs.workspaces.migrate.move_tasks.points.point3_subpoints.point2', {
				to: 'Legal Admin'
			}),
			this.intl.t('fs.workspaces.migrate.move_tasks.points.note')
		].join(' '), 'Move Tasks Text Container is displayed');

		this.server.post('/api/_/workspaces/data-migration', {}, 202);
		this.server.get('/api/_/workspaces/data-migration/status', () => ({
			"status": 2,
			"progress_percentage": 50,
			"module": "task",
			"target_workspace": "Legal Admin"
		}));
		await Migrate.clickMoveTaskModalProceed();

		assert.false(Migrate.isTabsVisible, 'Tabs are not visible when movement is in progress');
		assert.true(Migrate.isStatusPageContainerVisible, 'Status page container is visible')
		assert.equal(Migrate.statusPageHeading, this.intl.t('fs.workspaces.migrate.status_tab.tasks.header.in_progress'), 'Status page heading is displayed');
		assert.equal(Migrate.statusPageInfoMsg, this.intl.t('fs.workspaces.migrate.status_tab.tasks.body.in_progress', {
			destination: 'Legal Admin'
		}), 'Status page info message is displayed');
	});

	test('Should show toaster on filter condition api failure', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 1,
			tickets: [],
		}));

		this.server.get('/api/_/ws/:workspaceId/ticket/filter_fields', () => [
			{
				name: 'ticket',
				label: 'Ticket Forms',
				multilevel: true,
				choices: [
					{
						name: 'ticket_type',
						label: 'Type',
						field_type: 'default_ticket_type',
						dom_type: 'dropdown',
						module_name: 'ticket',
						choices: {
							Incident: 'Incident',
							'Service Request': 'Service Request',
							'Major Incident': 'Major Incident',
						},
					},
				],
			}
		]);
		
		this.server.get('/api/_/ws/:workspaceId/task/filter_fields', () => [
			{
				name: 'task',
				label: 'task',
				multilevel: true,
				choices: []
			}
		]);

		await renderComponent();
		await Migrate.tabs.objectAt(1).click();

		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Type');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.is:()');
		await FormFields.clickOn('Incident');

		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_VALIDATION_ERROR), 400);
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});

		await Migrate.clickApplyFilter();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Conditions length should not exceed 2000 characters', 'Conditions validation error message is displayed');
	});

	test('Should show warning on fetch ticket count failure', async function (assert) {
		let warningToastrSpy = spyFlashMessage('warning');
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));
		this.server.get('api/_/tickets', {}, 400);

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		await Migrate.clickApplyFilter();

		assert.ok(warningToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Failure toaster is displayed');
	});

	test('should show Incident not enabled warning modal', async function (assert) {
		let ws = {
			id: 2,
			name: 'IT workspace test',
			description: 'Best for managing IT related issues and service requests',
			primary: true,
			state: 'active',
			"preferences": {
				"logo_id": 1
			},
			"template_type": "it",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
		};
		const workspaces = [ws, ...workspaceListData.workspaces].map((workspace) => workspace.name === 'Legal Admin' ? { ...workspace, template_type: 'it' } : workspace);
		await this.store.pushPayload({ 'workspaces': workspaces });
		this.server.get('/api/_/data-migration-mappings', () => ({ data_migration_mappings: MIGRATION_MAPPINGS }));
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));
		this.server.get('/api/_/tickets', () => ({
			count: 8,
			tickets: [],
		}));
		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		assert.ok(true);

		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();

		assert.true(Migrate.incidentNotEnabledWarningModalVisible, 'Incident not enabled warning modal is visible');

		await Migrate.clickIncidentNotEnabledWarningModalSubmit();

		assert.false(Migrate.incidentNotEnabledWarningModalVisible, 'Incident not enabled warning modal is closed');
	});

	test('should show confirmation on closing the ticket modal', async function (assert) {
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();
		await Migrate.clickSetConditionsClose();

		assert.true(Migrate.confirmCloseSetConditionsModalTitleVisible, 'Clode confirmation modal opened');
		await Migrate.confirmSetConditionsClose();
	});

	test('should show confirmation on closing the task modal', async function (assert) {
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT, temp_features: [],
		});
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/task/filter-condition', (request) => ({
			...request.requestBody,
		}));

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		await Migrate.moveItemTypeRadios.objectAt(1).click();

		await Migrate.clickSetConditionsClose();

		assert.true(Migrate.confirmCloseSetConditionsModalTitleVisible, 'Clode confirmation modal opened');
		await Migrate.confirmSetConditionsClose();
	});

	test('should reload the set conditions tab if the target workspace is deleted and while clicking proceed', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: MIGRATION_MAPPINGS,
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			"description": "Validation failed",
			"errors": [
				{
					"field": "target_workspace_id",
					"message": "Target Workspace does not exist. Review the condition.",
					"code": "invalid_value"
				}
			]
		}), 400);

		this.server.get('/api/_/tickets', () => ({
			count: 1,
			tickets: [],
		}));

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({}));
		await Migrate.clickSetConditionsProceed();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Target Workspace does not exist. Review the condition.', 'Failure toastr message is displayed');

		// check that fields are empty (API behaviour)
		assert.equal(Migrate.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
	});

	test("should reload the set conditions tab when target workspace is deleted and user clicks on save", async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 1,
			tickets: [],
		}));

		await renderComponent()
		await Migrate.tabs.objectAt(1).click();

		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({
			"description": "Validation failed",
			"errors": [
				{
					"field": "target_workspace_id",
					"message": "Target Workspace does not exist. Review the condition.",
					"code": "invalid_value"
				}
			]
		}), 400);

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({}));
		await Migrate.clickApplyFilter();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Target Workspace does not exist. Review the condition.', 'Failure toastr message is displayed');

		// check that fields are empty (API behaviour)
		assert.equal(Migrate.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
	});

	test('show workspace migration in progress warning if there is a migration in progress', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 1,
			tickets: [],
		}));

		await renderComponent();
		await Migrate.tabs.objectAt(1).click();

		// message will come from API
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({
			code: 'workspace_data_migration_in_progress',
			message: 'Workspace data migration is in progress'
		}), 400);

		await Migrate.clickApplyFilter();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Workspace data migration is in progress', 'Failure toastr message is displayed');
	});

	test('highlight deleted fields with deleted field message when there are deleted fields in the condition and user presses save and apply', async function (assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 1,
			tickets: [],
		}));

		await renderComponent();
		await Migrate.tabs.objectAt(1).click();

		// Mock field deleted validation
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => (DELETED_FIELD_VALIDATION), 400);
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => { });

		await Migrate.clickApplyFilter();

		assert.equal(Migrate.conditionRules.objectAt(0).errorMessage, this.intl.t('fs.validation.condition_modified'), 'Error message is displayed');
	});

	test('shows error toastr when fetchSavedConditions fails', async function (assert) {
		assert.expect(2);
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/ws/:workspaceId/ticket/filter_fields', () => [
			{
				name: 'ticket',
				label: 'Ticket Forms',
				multilevel: true,
				choices: []
			}
		]);

		this.server.get('/api/_/ws/:workspaceId/task/filter_fields', () => [
			{
				name: 'task',
				label: 'task',
				multilevel: true,
				choices: []
			}
		]);

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {
			return new Response(500, { 'Content-Type': 'application/json' }, JSON.stringify({ message: 'Internal server error' }));
		}, 500);

		await renderComponent();
		await Migrate.tabs.objectAt(1).click();

		try {
			await waitFor(() => {
				return failureToastrSpy.calledOnce;
			}, { timeout: 2000 });
		} catch (e) {
			// waitFor timeout - toastr may not have been called yet
		}

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed when fetchSavedConditions fails');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Internal Server Error', 'Error message is displayed correctly');
	});

	test('locally saved data is not lost on switch between move task and ticket', async function (assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => { });
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => { });

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		assert.equal(Migrate.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
		assert.equal(Migrate.conditionRuleAttributes.length, 0, 'No conditions are present');

		// Select Move Tasks
		await Migrate.moveItemTypeRadios.objectAt(1).click();

		assert.equal(Migrate.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
		assert.equal(Migrate.conditionRuleAttributes.length, 0, 'No conditions are present');

		// dont click on save
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');

		await Migrate.clickAddCondition();
		await FormFields.clickOn('Parent Type');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.is:()');
		await FormFields.clickOn('change');

		// Switch back to Move Tickets
		await Migrate.moveItemTypeRadios.objectAt(0).click();
		// task conditions shouldn't appear
		assert.equal(Migrate.conditionRuleAttributes.length, 0, 'No conditions are present');

		// Switch back to Move Tasks
		await Migrate.moveItemTypeRadios.objectAt(1).click();
		// task conditions should appear
		assert.equal(Migrate.conditionRuleAttributes.length, 1, 'Conditions are present');
		assert.equal(Migrate.targetWorkspaceName, 'Legal Admin', 'Target workspace is selected');

		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TASKS));
		this.server.post('/api/_/workspaces/data-migration/task/filter-condition', (request) => ({
			...request.requestBody,
		}));

		await Migrate.clickApplyFilter();
		assert.equal(Migrate.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tasks')
		})}: ${0}`, '0 tickets message is displayed');
	});

	test('show error toast when filter_fields api fails', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => { });
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => { });

		this.server.get(
			'/api/_/ws/:workspaceId/ticket/filter_fields',
			() => { },
			400
		);

		this.server.get(
			'/api/_/ws/:workspaceId/task/filter_fields',
			() => { },
			400
		);

		await renderComponent();

		await Migrate.tabs.objectAt(1).click();

		assert.ok(failureToastrSpy.calledTwice, 'Failure toastr is displayed');
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			"Expected failure toastr is shown"
		);
	});

	test('if task count api fails, show 0 by default and disable proceed', async function (assert) {
		assert.expect(3);
		let warningToastrSpy = spyFlashMessage('warning');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => { });
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => { });

		await renderComponent();
		await Migrate.tabs.objectAt(1).click();
		await Migrate.moveItemTypeRadios.objectAt(1).click();

		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Agent');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.autocompleteSelectMultipleByText('field_0', 'Support', 'Support');
		this.server.post('/api/_/workspaces/data-migration/task/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tasks', () => { }, 400);

		await Migrate.clickApplyFilter();

		assert.ok(warningToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.ok(warningToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			"Expected failure toastr is shown"
		);

		assert.equal(Migrate.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tasks')
		})}: ${0}`, '0 task message is displayed');
	});

	test('if target workspace is deleted at the final confirmation step, and user clicks on proceed, reload the set conditions', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 1,
			tickets: [],
		}));

		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));

		this.server.post('/api/_/workspaces/data-migration', () => ({
			"description": "Validation failed",
			"errors": [
				{
					"field": "target_workspace_id",
					"message": "Target Workspace does not exist. Review the condition.",
					"code": "invalid_value"
				}
			]
		}), 400);

		await renderComponent();
		await Migrate.tabs.objectAt(1).click();

		// apply filter
		await Migrate.clickApplyFilter();
		// proceed
		await Migrate.clickSetConditionsProceed();
		await Migrate.clickFieldsMissingModalProceed();

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({}));

		await Migrate.clickConfirmMigrationModalProceed();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Target Workspace does not exist. Review the condition.', 'Failure toastr message is displayed');

		assert.equal(Migrate.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
		assert.equal(Migrate.conditionRuleAttributes.length, 0, 'No conditions are present');
	});

	test('should show warning if the tickets count is greater than 10K', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		await renderComponent();
		await Migrate.tabs.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Agent');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.autocompleteSelectMultipleByText('field_0', 'Support', 'Support');

		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 10001,
			tickets: [],
		}));

		await Migrate.clickApplyFilter();
		assert.true(Migrate.isMaxLimitWarningPresent, 'Max limit warning is displayed');
	});

	test('on click back to migration, land on agent group mapping tab', async function (assert) {
		this.server.get('/api/_/workspaces/data-migration/status', () => ({
			"status": 4,
			"progress_percentage": 0
		}));

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		await renderComponent();
		assert.false(Migrate.isTabsVisible, 'Tabs are not visible when migration state is in error');
		assert.equal(Migrate.statusPageHeading, this.intl.t('fs.applications.list.SAM_list_ajax_error'),
			'Error message is displayed');
		await Migrate.clickStatusPageBack();
		assert.true(Migrate.isTabsVisible, 'Tabs are visible');
		assert.true(Migrate.tabs.objectAt(0).isActive, 'Agent Group Mapping tab is active');
	});

	test('show move failure message when oncall feature enabled', async function (assert) {
		assert.expect(2);
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			features: [...ESM_TEST_ACCOUNT.features, 'oncall_scheduling']
		});

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		await renderComponent();
		await Migrate.tabs.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Type');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.is'));
		await FormFields.clickOn('Incident');

		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 2,
			tickets: [],
		}));

		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));

		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.impactWarningPoints.length, 5, 'Oncall warming message is displayed');
		await Migrate.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Incident');
		await FormFields.clickOn('Service Request');
		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.impactWarningPoints.length, 4, 'Oncall warming message is not rendered when service request been selected as type');
	});

	test('when ticket status filter is Closed or Resolved only, do not show warning', async function (assert) {
		assert.expect(17);
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: MIGRATION_MAPPINGS,
		}));
		await renderComponent();
		await Migrate.tabs.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await Migrate.clickAddCondition();
		await FormFields.clickOn('Agent');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.autocompleteSelectMultipleByText('field_0', 'Support', 'Support');

		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tickets', () => ({
			count: 2,
			tickets: [],
		}));

		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));

		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(Migrate.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.equal(Migrate.fieldsMissingImpactWarning, this.intl.t('fs.workspaces.migrate.impact_warning'), 'Impact warning is displayed');
		assert.true(Migrate.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is Present when no status is selected');

		await Migrate.clickFieldsMissingModalCancel();
		await Migrate.clickAddCondition();
		await FormFields.clickOnExactDropdownOption('Status');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.is'));
		await FormFields.clickOn('Open');
		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(Migrate.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.equal(Migrate.fieldsMissingImpactWarning, this.intl.t('fs.workspaces.migrate.impact_warning'), 'Impact warning is displayed');
		assert.true(Migrate.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is Present when Open status is selected');

		await Migrate.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Open');
		await FormFields.clickOn('Closed');
		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(Migrate.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.false(Migrate.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is not Present when Closed status is selected');

		await Migrate.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Closed');
		await FormFields.clickOn('Resolved');
		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(Migrate.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.false(Migrate.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is not Present when Resolved status is selected');

		await Migrate.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Resolved');
		await FormFields.clickOn('Pending');
		await Migrate.clickApplyFilter();
		await Migrate.clickSetConditionsProceed();
		assert.equal(Migrate.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(Migrate.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.true(Migrate.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is Present when Pending status is selected');
	});
})
