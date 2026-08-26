import { module, test, skip } from 'qunit';
import { visit } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import MoveToolPage from 'freshservice/tests/pages/components/admin/module-workspaces/migrate';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { CONDITIONS_IN_REDIS_CACHE_TICKETS, CONDITIONS_IN_REDIS_CACHE_TASKS } from './cache-data';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// Migration Tool is a temporary module, will be deleted when tools is deprecated

const TEST_USER = {
	isAdmin: true,
	isPlayGod: true,
	scopes: [],
	privileges: ['admin_tasks'],
	userData: {
		privileged_workspaces: { view_admin: [8, 11, 9, 12, 2, 23, 30]}
	}
}

const TEST_ACCOUNT = {
	features: [],
	temp_features: ['ws_data_migration', 'esm_enhancements', 'ws_configs_migration'],
	is_single_ws_mode: false,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
}

const sampleMigration = {
	"id": 710000220,
	"created_at": "2024-04-23T11:04:31+05:30",
	"updated_at": "2024-04-23T11:04:34+05:30",
	"status": 3,
	"source_workspace_id": 2,
	"target_workspace_id": 30,
	"total_count": 2,
	"moved_count": 1,
	"created_by": 1,
	"filters": [
			{
					"value": "Incident",
					"ff_name": "default",
					"operator": "is",
					"condition": "Type"
			},
			{
					"value": "Resolved, Closed",
					"ff_name": "default",
					"operator": "is_in",
					"condition": "Status"
			}
	],
	"url": "https://parent-child-new3.attachments.freshgenie.com/data/helpdesk/attachments/staging/1174/original/tickets-April-23-2024-11_04.csv?response-content-type=application/octet-stream&Expires=1713937290&Signature=AJudehO~gNmIbcCUffF0NazQ3SqKhAiZShOD9RyyONi4ZlWaUpAZDILP9l~9tXQ8z0foBSrf2CPUq4hPVLOPjD8qVEQs1SSbxevW1WlWFAfOJh0aZzm-GxT86FBwVs0~C4rTfkZWO-e~tHb4LV-Y3kJE8o1aCONha2IYxXj6fApY9QqwmfVQYsYnqIui1HmXnNeCsNwG-4tUW-wfx99IGFEz20cMo63v9KWltj5OaIh8WgvglpCZiIVdfxhuqgBjmbOFbXALY1EPZ~3Y8LF-46fr9OJC-bygg-dWzz2lJBMrt1oupfPfL0ESoo~8Ka4LFi-rwnDbIqKEM~2qb4fG1w__&Key-Pair-Id=K1A1YPEKN10RSV"
};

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

const DELETED_FIELD_VALIDATION = {
	"description" : "Validation failed",
	"errors" : [
			{
					"field": "base",
					"message": "{\"error\":\"One or more fields have been deleted. Review the condition.\",\"fields_deleted\":[\"ticket_type\"]}",
					"code": "invalid_value"
			}
	]
}


module('Acceptance | module workspaces/migrate', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		await this.store.unloadAll('workspace');
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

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

		this.server.get('/api/_/workspaces/data-migration/status', () => ({
			"status":0,
			"progress_percentage":0
		}));

		this.server.get('/api/_/data-migration-mappings', () => ({
			'data_migration_mappings': []
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});

		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => {});
	})

	hooks.afterEach(async function() {
		await this.store.unloadAll('workspace');
	})

	test('End to end usage test of WS Move Tickets tool', async function(assert){
		let warningToastrSpy = spyFlashMessage('warning');
		await visit('/admin/workspaces/migrate/tickets');

		assert.equal(MoveToolPage.title, this.intl.t('fs.workspaces.migrate.move_items_label'), 'Move tickets title is displayed');

		assert.equal(MoveToolPage.tabs.length, 3, 'Three tabs are displayed');
		assert.equal(MoveToolPage.tabs.objectAt(0).title, this.intl.t('fs.workspaces.migrate.tabs.map_agent_groups'), 'Map Agent Groups tab is displayed');
		assert.equal(MoveToolPage.tabs.objectAt(1).title, this.intl.t('fs.workspaces.migrate.tabs.set_conditions'), 'Set Conditions tab is displayed');
		assert.equal(MoveToolPage.tabs.objectAt(2).title, this.intl.t('fs.workspaces.migrate.tabs.moved_tickets_history'), 'History tab is displayed');

		// Zero mappings
		assert.equal(MoveToolPage.zeroMappingsMessage, [
			this.intl.t('fs.workspaces.migrate.map_agent_groups.zero_map_message.part1')
		].join(' '), 'Zero mappings message is displayed');

		assert.true(MoveToolPage.isSidebarVisible, 'Sidebar is visible');
		assert.equal(MoveToolPage.sideBarHeading, this.intl.t('fs.common.key_points'), 'Sidebar heading is displayed');
		assert.equal(MoveToolPage.sidebarPoints.length, 5, 'Five sidebar points are displayed');
		const points = [
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point1'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point2'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point3'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point4'),
			this.intl.t('fs.workspaces.migrate.migrate_tickets_feature_points.point5')
		];
		assert.equal(MoveToolPage.sidebarPoints.objectAt(0).point, points[0], 'First sidebar point is displayed');
		assert.equal(MoveToolPage.sidebarPoints.objectAt(1).point, points[1], 'Second sidebar point is displayed');
		assert.equal(MoveToolPage.sidebarPoints.objectAt(2).point, points[2], 'Third sidebar point is displayed');
		assert.equal(MoveToolPage.sidebarPoints.objectAt(3).point, points[3], 'Fourth sidebar point is displayed');
		assert.equal(MoveToolPage.sidebarPoints.objectAt(4).point, points[4], 'Fifth sidebar point is displayed');

		await MoveToolPage.clickAddMapping();

		assert.true(MoveToolPage.addMappingModalVisible, 'Add Mapping modal is visible');
		assert.equal(MoveToolPage.addMappingModal.title,
			this.intl.t('fs.common.add_mapping'), 'Add mapping title is displayed');

		assert.equal(MoveToolPage.addMappingModal.subheading,
			this.intl.t('fs.workspaces.migrate.map_workspaces'), 'Add mapping subheading is displayed');

		// primary should be selected by default
		const primaryWorkspace = this.store.peekRecord('workspace', 2);
		assert.equal(MoveToolPage.addMappingModal.sourceWorkspaceName, primaryWorkspace.name, 'Primary workspace is selected by default');

		// check if add new mapping group btn is disabld by default
		assert.true(MoveToolPage.addMappingModal.isAddNewAgentGroupMappingBtnDisabled, 'Add new mapping group button is disabled by default');

		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		assert.false(MoveToolPage.addMappingModal.isAddNewAgentGroupMappingBtnDisabled, 'Add new mapping group button is enabled after selecting target workspace');

		await MoveToolPage.addMappingModal.clickSaveMapping();

		assert.ok(warningToastrSpy.calledOnce, 'Warning toastr is displayed');
		assert.equal(warningToastrSpy.firstCall.args[0], this.intl.t('fs.workspaces.migrate.atleast_one_mapping'), 'Warning toastr message is displayed');

		await MoveToolPage.addMappingModal.clickAddNewAgentGroupMappingBtn();

		await FormFields.selectBasicDropdownByClassName('mapped-group .source-group-select', 'Change Team');
		await FormFields.selectBasicDropdownByClassName('mapped-group .target-group-select', 'Legal - Change Team');

		await MoveToolPage.addMappingModal.clickAddNewAgentGroupMappingBtn();

		await FormFields.selectBasicDropdownByClassName('mapped-group .source-group-select', 'Database Team');
		await FormFields.selectBasicDropdownByClassName('mapped-group .target-group-select', 'Legal - Change Team');

		await MoveToolPage.addMappingModal.mappedGroups.objectAt(1).clickRemoveMappedGroup();

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				MIGRATION_MAPPINGS[0]
			],
		}));

		await MoveToolPage.addMappingModal.clickSaveMapping();

		// saved temporary state from redis-cache
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({
			conditions: [],
		}));

		await MoveToolPage.clickAddMapping();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Test workspace');

		await MoveToolPage.addMappingModal.clickAddNewAgentGroupMappingBtn();

		await FormFields.selectBasicDropdownByClassName('mapped-group .source-group-select', 'Change Team');
		await FormFields.selectBasicDropdownByClassName('mapped-group .target-group-select', 'Change Team');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		await MoveToolPage.addMappingModal.clickSaveMapping();

		await MoveToolPage.migrationCards.objectAt(0).editBtn();
		assert.equal(MoveToolPage.addMappingModal.title,
			this.intl.t('fs.common.edit_mapping'), 'Edit mapping title is displayed');

		await MoveToolPage.addMappingModal.clickCancelMapping();

		// delete a mapping
		await MoveToolPage.migrationCards.objectAt(1).deleteBtn();
		assert.equal(MoveToolPage.confirmDeleteMappingTitle, this.intl.t('fs.workspaces.migrate.delete_mapping.delete_mapping_title'), 'Confirm delete title is displayed');
		assert.equal(MoveToolPage.confirmDeleteMappingBody, this.intl.t('fs.workspaces.migrate.delete_mapping.confirm_delete_body', { to: "Test workspace" }), 'Confirm delete body is displayed');

		await MoveToolPage.confirmDeleteMapping();

		await MoveToolPage.clickProceed();

		assert.true(MoveToolPage.isClickApplyDisabled, 'Apply button is disabled by default');
		assert.true(MoveToolPage.isAddConditionBtnDisabled, 'Add condition button is disabled by default');
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		assert.false(MoveToolPage.isAddConditionBtnDisabled, 'Add condition button is enabled after selecting target workspace');

		await MoveToolPage.clickAddCondition();
		await FormFields.clickOn('Type');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.is:()');
		await FormFields.clickOn('Incident');

		// cover delete a row
		await MoveToolPage.clickAddCondition();
		await FormFields.clickOn('Group');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.includes:()');
		await FormFields.autocompleteSelectMultipleByText('field_1', 'Team', 'Team');

		await MoveToolPage.conditionRules.objectAt(1).clickRemoveCondition();

		// Add group condition again
		await MoveToolPage.clickAddCondition();
		await FormFields.clickOn('Group');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.includes:()');
		await FormFields.autocompleteSelectMultipleByText('field_1', 'Team', 'Team');

		assert.false(MoveToolPage.isClickApplyDisabled, 'Apply button is enabled after adding condition');

		// saves temporary state in redis cache
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', (request) => ({
			...request.requestBody,
		}));

		// test if proceed stays disabled if count is 0
		this.server.get('/api/_/tickets', () => ({
				count: 0,
				tickets: [],
		}));

		await MoveToolPage.clickApplyFilter();
		assert.equal(MoveToolPage.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tickets')
		})}: ${0}`, '0 tickets message is displayed');
		assert.true(MoveToolPage.isSetConditionsProceedDisabled, 'Proceed button is disabled when no tickets are found');

		this.server.get('/api/_/tickets', () => ({
			count: 8,
			tickets: [],
		}));

		await MoveToolPage.clickApplyFilter();
		assert.equal(MoveToolPage.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tickets')
		})}: ${8}`, '8 tickets message is displayed');
		assert.false(MoveToolPage.isSetConditionsProceedDisabled, 'Proceed button is enabled when tickets are found');

		// simulate fetched state from redis cache
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TICKETS));
		// simulate visit back to the page
		await visit('/admin/workspaces/migrate/');
		await visit('/admin/workspaces/migrate/tickets');
		// go to set conditions
		await MoveToolPage.tabs.objectAt(1).click();

		this.server.post('/api/_/workspaces/data-migration/ticket/validate', () => ({
			ticket_fields: ['Test 1'],
			sr_fields: ['test/this/path/sr'],
			ticket_fields_diff: [],
			service_item_diff: [],
			incident_not_enabled: true,
			destination_incident_type: 'Request'
		}));

		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.equal(MoveToolPage.fieldsNotPresentTitle, this.intl.t('fs.workspaces.migrate.field_not_present.title'), 'Fields not present title is displayed');
		assert.equal(MoveToolPage.ticketFieldsValidationPanelTitle, this.intl.t('fs.workspaces.migrate.ticket_fields'), 'Ticket fields title is displayed');
		assert.equal(MoveToolPage.serviceItemValidationPanelTitle, this.intl.t('fs.workspaces.migrate.service_item_fields'), 'Service item fields title is displayed');
		assert.equal(MoveToolPage.impactAlertTitle, this.intl.t('fs.workspaces.migrate.impact_on_associations'), 'Impact alert title is displayed');
		assert.equal(MoveToolPage.impactAlertBody, this.intl.t('fs.workspaces.migrate.impact_on_association_description', { to: "Legal Admin", type: "Request" }), 'Impact alert body is displayed');

		await MoveToolPage.clickFieldsMissingModalProceed();
		assert.equal(MoveToolPage.confirmMigrationModalTitle, this.intl.t('fs.common.confirm_move'), 'Confirm migration modal title is displayed');

		await MoveToolPage.clickConfirmMigrationModalBack();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.equal(MoveToolPage.fieldsNotPresentTitle, this.intl.t('fs.workspaces.migrate.field_not_present.title'), 'Fields not present title is displayed');
		assert.equal(MoveToolPage.ticketFieldsValidationPanelTitle, this.intl.t('fs.workspaces.migrate.ticket_fields'), 'Ticket fields title is displayed');
		assert.equal(MoveToolPage.serviceItemValidationPanelTitle, this.intl.t('fs.workspaces.migrate.service_item_fields'), 'Service item fields title is displayed');
		assert.equal(MoveToolPage.impactAlertTitle, this.intl.t('fs.workspaces.migrate.impact_on_associations'), 'Impact alert title is displayed');
		assert.equal(MoveToolPage.impactAlertBody, this.intl.t('fs.workspaces.migrate.impact_on_association_description', { to: "Legal Admin", type: "Request" }), 'Impact alert body is displayed');

		await MoveToolPage.clickFieldsMissingModalProceed();
		assert.equal(MoveToolPage.confirmMigrationModalTitle, this.intl.t('fs.common.confirm_move'), 'Confirm migration modal title is displayed');

		// simulate 202 accepted
		this.server.post('api/_/workspaces/data-migration', {}, 202);
		this.server.get('api/_/workspaces/data-migration/status', () => ({
			"status": 2,
			"progress_percentage": 50,
			"target_workspace": "Legal Admin",
		}));

		await MoveToolPage.clickConfirmMigrationModalProceed();

		assert.false(MoveToolPage.isTabsVisible, 'Tabs are not visible when movement is in progress');
		assert.true(MoveToolPage.isStatusPageContainerVisible, 'Status page container is visible')
		assert.equal(MoveToolPage.statusPageHeading, this.intl.t('fs.workspaces.migrate.status_tab.tickets.header.in_progress'), 'Status page heading is displayed');
		assert.equal(MoveToolPage.statusPageInfoMsg, this.intl.t('fs.workspaces.migrate.status_tab.tickets.body.in_progress', {
			destination: 'Legal Admin'
		}), 'Status page info message is displayed');

		// simulate visit back to the page
		await visit('/admin/workspaces/migrate/');
		await visit('/admin/workspaces/migrate/tickets');
		this.server.get('api/_/workspaces/data-migration/status', () => ({
			"status": 2,
			"progress_percentage": 80
		}));
		assert.false(MoveToolPage.isTabsVisible, 'Tabs are not visible when movement is in progress');
		assert.true(MoveToolPage.isStatusPageContainerVisible, 'Status page container is visible')

		// After completion
		this.server.get('api/_/workspaces/data-migration/status', () => ({
			"status": 0,
			"progress_percentage": 0
		}));
		await visit('/admin/workspaces/migrate/');
		await visit('/admin/workspaces/migrate/tickets');
		assert.true(MoveToolPage.isTabsVisible, 'Tabs are visible after migration is completed');
		assert.false(MoveToolPage.isStatusPageContainerVisible, 'Status page container is not visible after migration is completed');

		// simulate no migrations
		this.server.get('/api/_/workspaces/data-migration/ticket', () => ({
			data_migrations: []
		}));

		await MoveToolPage.tabs.objectAt(2).click();
		assert.false(MoveToolPage.isSyncHistoryTableVisible, 'History table is not visible');
		assert.true(MoveToolPage.isEmptyStateContainerVisible, 'Empty state container is visible');
		assert.equal(MoveToolPage.emptyMsg, this.intl.t('fs.workspaces.migrate.no_migration_so_far'), 'Empty message is displayed');

		// simulate migrations present
		this.server.get('/api/_/workspaces/data-migration/ticket', () => ({
			data_migrations: [
				sampleMigration
			]
		}));

		await MoveToolPage.tabs.objectAt(1).click();
		await MoveToolPage.clickSetConditionsClose();
		await MoveToolPage.confirmSetConditionsClose();

		await visit('/admin/workspaces/migrate/');
		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(2).click();

		assert.true(MoveToolPage.isSyncHistoryTableVisible, 'History table is visible');

		await MoveToolPage.tabs.objectAt(1).click();

		assert.equal(MoveToolPage.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tickets')
		})}: ${8}`, '8 tickets message is displayed');

		this.server.get('/api/_/tickets', () => ({
			count: 6,
			tickets: [],
		}));

		await MoveToolPage.tabs.objectAt(2).click();
		await MoveToolPage.tabs.objectAt(1).click();

		assert.equal(MoveToolPage.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
			item_type: this.intl.t('fs.modules.Tickets')
		})}: ${6}`, '6 tickets message is displayed');
	});

	test('End to End test for Moving Tasks in tool', async function(assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();

		assert.equal(MoveToolPage.moveItemTypeRadios.objectAt(0).label, this.intl.t('fs.workspaces.migrate.final_migration_confirmation.initiate_migration'), 'Move Tickets is displayed');
		assert.equal(MoveToolPage.moveItemTypeRadios.objectAt(1).label, this.intl.t('fs.workspaces.migrate.move_tasks.heading'), 'Move Tasks is displayed');

		assert.true(MoveToolPage.moveItemTypeRadios.objectAt(0).isSelected, 'Move Tickets is selected by default');
		assert.false(MoveToolPage.moveItemTypeRadios.objectAt(1).isSelected, 'Move Tasks is not selected by default');

		// click on Task migration
		await MoveToolPage.moveItemTypeRadios.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');

		await MoveToolPage.clickAddCondition();

		await FormFields.clickOn('Agent');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.autocompleteSelectMultipleByText('field_0', 'Support', 'Support');

		await MoveToolPage.clickAddCondition();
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

		await MoveToolPage.clickApplyFilter();

		await MoveToolPage.clickSetConditionsProceed();

		assert.true(MoveToolPage.moveTaskModalVisible, 'Move Tasks modal is visible');
		assert.equal(MoveToolPage.moveTaskModalTitle, this.intl.t('fs.common.confirm_move'), 'Move Tasks Title is displayed');
		assert.equal(MoveToolPage.moveTaskModalTextContainer, [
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
		await MoveToolPage.clickMoveTaskModalProceed();

		assert.false(MoveToolPage.isTabsVisible, 'Tabs are not visible when movement is in progress');
		assert.true(MoveToolPage.isStatusPageContainerVisible, 'Status page container is visible')
		assert.equal(MoveToolPage.statusPageHeading, this.intl.t('fs.workspaces.migrate.status_tab.tasks.header.in_progress'), 'Status page heading is displayed');
		assert.equal(MoveToolPage.statusPageInfoMsg, this.intl.t('fs.workspaces.migrate.status_tab.tasks.body.in_progress', {
			destination: 'Legal Admin'
		}), 'Status page info message is displayed');

		// After completion
		this.server.get('api/_/workspaces/data-migration/status', () => ({
			"status": 0,
			"progress_percentage": 0
		}));
		await visit('/admin/workspaces/migrate/');
		await visit('/admin/workspaces/migrate/tickets');
		assert.true(MoveToolPage.isTabsVisible, 'Tabs are visible after migration is completed');
		assert.false(MoveToolPage.isStatusPageContainerVisible, 'Status page container is not visible after migration is completed');
	})

	test('reload the set conditions tab when target workspace is deleted and user clicks on proceed', async function (assert) {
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

	await visit('/admin/workspaces/migrate/tickets');
	await MoveToolPage.tabs.objectAt(1).click();

	this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({}));
	await MoveToolPage.clickSetConditionsProceed();

	assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
	assert.equal(failureToastrSpy.firstCall.args[0], 'Target Workspace does not exist. Review the condition.', 'Failure toastr message is displayed');

	// check that fields are empty (API behaviour)
	assert.equal(MoveToolPage.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
	});

	test("reload the set conditions tab when target workspace is deleted and user clicks on save", async function (assert) {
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

	await visit('/admin/workspaces/migrate/tickets');
	await MoveToolPage.tabs.objectAt(1).click();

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
	await MoveToolPage.clickApplyFilter();

	assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
	assert.equal(failureToastrSpy.firstCall.args[0], 'Target Workspace does not exist. Review the condition.', 'Failure toastr message is displayed');

	// check that fields are empty (API behaviour)
	assert.equal(MoveToolPage.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
	})

	test('show workspace migration in progress warning if there is a migration in progress', async function(assert) {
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

		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();

		// message will come from API
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({
			code: 'workspace_data_migration_in_progress',
			message: 'Workspace data migration is in progress'
		}), 400);

		await MoveToolPage.clickApplyFilter();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Workspace data migration is in progress', 'Failure toastr message is displayed');
	});

	test('show workspace migration blocked  if there is a migration already reached threshold of failure', async function(assert) {
		assert.expect(2)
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

		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();

		// message will come from API
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({
			code: 'workspace_data_migration_blocked',
			message: 'You\'ve reached the maximum limit for this action. Please contact our support team at support@freshservice.com'
		}), 400);

		await MoveToolPage.clickApplyFilter();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'You\'ve reached the maximum limit for this action. Please contact our support team at support@freshservice.com', 'Failure toastr message is displayed');
	});

	test('highlight deleted fields with deleted field message when there are deleted fields in the condition and user presses save and apply', async function(assert) {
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

		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();

		// Mock field deleted validation
		this.server.post('/api/_/workspaces/data-migration/ticket/filter-condition', () => (DELETED_FIELD_VALIDATION), 400);
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});

		await MoveToolPage.clickApplyFilter();

		await assert.equal(MoveToolPage.conditionRules.objectAt(0).errorMessage, this.intl.t('fs.validation.condition_modified'), 'Error message is displayed');
	});

	test('locally saved data is not lost on switch between move task and ticket', async function(assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => {});

		await visit('/admin/workspaces/migrate/tickets');

		await MoveToolPage.tabs.objectAt(1).click();

		assert.equal(MoveToolPage.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
		assert.equal(MoveToolPage.conditionRuleAttributes.length, 0, 'No conditions are present');

		// Select Move Tasks
		await MoveToolPage.moveItemTypeRadios.objectAt(1).click();

		assert.equal(MoveToolPage.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
		assert.equal(MoveToolPage.conditionRuleAttributes.length, 0, 'No conditions are present');

		// dont click on save
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');

		await MoveToolPage.clickAddCondition();
		await FormFields.clickOn('Parent Type');
		await FormFields.clickOn('t:fs.oncall_schedule.ep.show.condition.operators.is:()');
		await FormFields.clickOn('change');

		// Switch back to Move Tickets
		await MoveToolPage.moveItemTypeRadios.objectAt(0).click();
		// task conditions shouldn't appear
		assert.equal(MoveToolPage.conditionRuleAttributes.length, 0, 'No conditions are present');

		// Switch back to Move Tasks
		await MoveToolPage.moveItemTypeRadios.objectAt(1).click();
		// task conditions should appear
		assert.equal(MoveToolPage.conditionRuleAttributes.length, 1, 'Conditions are present');
		assert.equal(MoveToolPage.targetWorkspaceName, 'Legal Admin', 'Target workspace is selected');

		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => (CONDITIONS_IN_REDIS_CACHE_TASKS));
		this.server.post('/api/_/workspaces/data-migration/task/filter-condition', (request) => ({
			...request.requestBody,
		}));

		await MoveToolPage.clickApplyFilter();
		assert.equal(MoveToolPage.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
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

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => {});

		this.server.get(
			'/api/_/ws/:workspaceId/ticket/filter_fields',
			() => {},
			400
		);

		this.server.get(
			'/api/_/ws/:workspaceId/task/filter_fields',
			() => {},
			400
		);

		await visit('/admin/workspaces/migrate/tickets');

		await MoveToolPage.tabs.objectAt(1).click();

		assert.ok(failureToastrSpy.calledTwice, 'Failure toastr is displayed');
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			"Expected failure toastr is shown"
		);
	});

	test('if task count api fails, show 0 by default and disable proceed', async function (assert) {
		let warningToastrSpy = spyFlashMessage('warning');

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});
		this.server.get('/api/_/workspaces/data-migration/task/filter-condition', () => {});

		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();
		await MoveToolPage.moveItemTypeRadios.objectAt(1).click();

		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await MoveToolPage.clickAddCondition();
		await FormFields.clickOn('Agent');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'));
		await FormFields.autocompleteSelectMultipleByText('field_0', 'Support', 'Support');
		this.server.post('/api/_/workspaces/data-migration/task/filter-condition', (request) => ({
			...request.requestBody,
		}));

		this.server.get('/api/_/tasks', () => {}, 400);

		await MoveToolPage.clickApplyFilter();

		assert.ok(warningToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.ok(warningToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			"Expected failure toastr is shown"
		);

		assert.equal(MoveToolPage.appliedFilterMsg, `${this.intl.t('fs.workspaces.migrate.set_conditions.filtered_count', {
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

		this.server.post('api/_/workspaces/data-migration', () => ({
			"description": "Validation failed",
			"errors": [
					{
							"field": "target_workspace_id",
							"message": "Target Workspace does not exist. Review the condition.",
							"code": "invalid_value"
					}
			]
		}), 400);

		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();

		// apply filter
		await MoveToolPage.clickApplyFilter();
		// proceed
		await MoveToolPage.clickSetConditionsProceed();
		await MoveToolPage.clickFieldsMissingModalProceed();

		this.server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => ({}));

		await MoveToolPage.clickConfirmMigrationModalProceed();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is displayed');
		assert.equal(failureToastrSpy.firstCall.args[0], 'Target Workspace does not exist. Review the condition.', 'Failure toastr message is displayed');

		assert.equal(MoveToolPage.targetWorkspace, this.intl.t('fs.workspaces.migrate.select_target_workspace'), 'Target workspace is empty');
		assert.equal(MoveToolPage.conditionRuleAttributes.length, 0, 'No conditions are present');
	});

	test('if count is greater than 10k, show warning', async function(assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await MoveToolPage.clickAddCondition();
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

		await MoveToolPage.clickApplyFilter();
		assert.true(MoveToolPage.isMaxLimitWarningPresent, 'Max limit warning is displayed');
	});

	skip('on click back to migration, land on agent group mapping tab', async function(assert) {
		this.server.get('/api/_/workspaces/data-migration/status', () => ({
			"status":4,
			"progress_percentage":0
		}));

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));

		await visit('/admin/workspaces/migrate/tickets');
		assert.false(MoveToolPage.isTabsVisible, 'Tabs are not visible when migration state is in error');
		assert.equal(MoveToolPage.statusPageHeading, this.intl.t('fs.applications.list.SAM_list_ajax_error'),
			'Error message is displayed');
		await MoveToolPage.clickStatusPageBack();
		assert.true(MoveToolPage.isTabsVisible, 'Tabs are visible');
		assert.true(MoveToolPage.tabs.objectAt(0).isActive, 'Agent Group Mapping tab is active');
	});

	test('show move failure message when oncall feature enabled', async function(assert) {
		assert.expect(2);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			features: [...TEST_ACCOUNT.features, 'oncall_scheduling']
		});

		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await MoveToolPage.clickAddCondition();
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

		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.impactWarningPoints.length, 5, 'Oncall warming message is displayed');
		await MoveToolPage.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Incident');
		await FormFields.clickOn('Service Request');
		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.impactWarningPoints.length, 4, 'Oncall warming message is not rendered when service request been selected as type');
	});

	skip('when ticket status filter is Closed or Resolved only, donot show warning', async function(assert) {
		this.server.get('/api/_/data-migration-mappings', () => ({
			data_migration_mappings: [
				...MIGRATION_MAPPINGS
			],
		}));
		await visit('/admin/workspaces/migrate/tickets');
		await MoveToolPage.tabs.objectAt(1).click();
		await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
		await MoveToolPage.clickAddCondition();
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

		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(MoveToolPage.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.equal(MoveToolPage.fieldsMissingImpactWarning, this.intl.t('fs.workspaces.migrate.impact_warning'), 'Impact warning is displayed');
		assert.true(MoveToolPage.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is Present when no status is selected');

		await MoveToolPage.clickFieldsMissingModalCancel();
		await MoveToolPage.clickAddCondition();
		await FormFields.clickOn('Status');
		await FormFields.clickOn(this.intl.t('fs.oncall_schedule.ep.show.condition.operators.is'));
		await FormFields.clickOn('Open');
		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(MoveToolPage.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.equal(MoveToolPage.fieldsMissingImpactWarning, this.intl.t('fs.workspaces.migrate.impact_warning'), 'Impact warning is displayed');
		assert.true(MoveToolPage.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is Present when Open status is selected');

		await MoveToolPage.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Open');
		await FormFields.clickOn('Closed');
		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(MoveToolPage.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.false(MoveToolPage.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is not Present when Closed status is selected');

		await MoveToolPage.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Closed');
		await FormFields.clickOn('Resolved');
		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(MoveToolPage.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.false(MoveToolPage.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is not Present when Resolved status is selected');

		await MoveToolPage.clickFieldsMissingModalCancel();
		await FormFields.clickOn('Resolved');
		await FormFields.clickOn('Pending');
		await MoveToolPage.clickApplyFilter();
		await MoveToolPage.clickSetConditionsProceed();
		assert.equal(MoveToolPage.fieldsMissingModalTitle, this.intl.t('fs.common.attention'), 'Fields missing modal title is displayed');
		assert.true(MoveToolPage.fieldsMissingImpactWarningPresent, 'Impact warning is Present');
		assert.true(MoveToolPage.unresolvedTicketsImpactSectionPresent, 'Unresolved tickets impact section is Present when Pending status is selected');
	});
});
