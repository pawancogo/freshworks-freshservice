import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import previewPageObject from 'freshservice/tests/pages/admin/assignment-policies/preview';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { PROFICIENCY_LEVELS } from 'freshservice/constants/admin/manage-skills';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 8
};

const TEST_ACCOUNT_SKILLS_ENABLED = {
	isSingleWsMode: false,
	currentWorkspaceId: 8,
	isAgentSkillDataConfigured: true,
	subscription: {
		subscription_plan: 'Enterprise'
	},
	hasTempFeature: (feature) => feature === 'itsm_irp_agent_skills',
	hasFeature: (feature) => feature === 'skill_based_routing'
};

const MOCKED_AGENTS_GROUPS = {
	agents: [
		{
			id: 30,
			name: 'Test Agent 30',
			email: 'test.agent30@yopmail.com',
			deleted: false,
			member_of: [1, 2],
			group_ids: [1, 2],
			workspace_ids: [8],
			business_agent: false
		}
	],
	groups: [
		{ id: 1, name: "Group 1", agent_ids: [30], workspace_id: 8 },
		{ id: 2, name: "Group 2", agent_ids: [30], workspace_id: 8 },
	]
}

module('Integration | Component | admin/assignment-policies/preview', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
		this.sinon = getSinonContext();
		this.server.get('/api/_/bootstrap/agents_groups', () => {
			return MOCKED_AGENTS_GROUPS
		});
		this.agentsGroups = this.owner.lookup('service:agents-groups');
		await this.agentsGroups.taskInstance;
		this.server.createList('agent', 5, 'withSkills', 'withLoadBandwidth', 'withWorkSchedule', {
			preview_policy: true
		});

		// Default preview config
		this.previewConfig = {
			filterObject: {
				conditionType: 'all',
				conditions: []
			},
			policyConfig: {
				module_type: 'ticket',
				data: {
					assignment_config: {
						availability: true,
						load_score: 0,
						skill_score: 0
					}
				}
			}
		};
	});

	test('should render tickets when API returns results', async function (assert) {
		this.server.createList('ticket', 2);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');

		assert.equal(previewPageObject.entityCards.length, 2, 'should render 2 ticket cards');
	});

	test('should handle empty ticket results from API', async function (assert) {
		this.server.get('/api/_/tickets', () => ({ tickets: [] }));

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		assert.equal(previewPageObject.entityCards.length, 0, 'should not render ticket cards for empty results');
	});

	test('should render tickets with responder', async function (assert) {
		this.server.create('agent', MOCKED_AGENTS_GROUPS.agents[0]);
		this.server.createList('ticket', 2, {
			responder_id: 30
		});
		this.server.get('/api/_/tickets', (schema) => {
			return { tickets: schema.db.tickets, meta: { count: 2, has_next: false } };
		});

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		assert.equal(previewPageObject.entityCards.length, 2, 'should render 2 ticket cards with responder');
		assert.equal(previewPageObject.entityCards.objectAt(0).agentName, 'Test Agent 30', 'should render agent name for 1st ticket');
		assert.equal(previewPageObject.entityCards.objectAt(1).agentName, 'Test Agent 30', 'should render agent name for 2nd ticket');
	});

	test('should render tickets with group', async function (assert) {
		this.server.create('group', MOCKED_AGENTS_GROUPS.groups[0]);
		this.server.createList('ticket', 2, {
			group_id: 1
		});
		this.server.get('/api/_/tickets', (schema) => {
			return { tickets: schema.db.tickets, meta: { count: 2, has_next: false } };
		});
		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');

		assert.equal(previewPageObject.entityCards.length, 2, 'should render 2 ticket cards with group');
		assert.equal(previewPageObject.entityCards.objectAt(0).groupName, 'Group 1', 'should render group name for 1st ticket');
		assert.equal(previewPageObject.entityCards.objectAt(1).groupName, 'Group 1', 'should render group name for 2nd ticket');
	});

	test('should render tickets with both responder and group', async function (assert) {
		this.server.create('agent', MOCKED_AGENTS_GROUPS.agents[0]);
		this.server.create('group', MOCKED_AGENTS_GROUPS.groups[0]);
		this.server.createList('ticket', 2, {
			responder_id: 30,
			group_id: 1
		});
		this.server.get('/api/_/tickets', (schema) => {
			return { tickets: schema.db.tickets, meta: { count: 2, has_next: false } };
		});
		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');

		assert.equal(previewPageObject.entityCards.length, 2, 'should render 2 ticket cards with both');
		assert.equal(previewPageObject.entityCards.objectAt(0).agentName, 'Test Agent 30', 'should render agent name for 1st ticket');
		assert.equal(previewPageObject.entityCards.objectAt(1).agentName, 'Test Agent 30', 'should render agent name for 2nd ticket');
		assert.equal(previewPageObject.entityCards.objectAt(0).groupName, 'Group 1', 'should render group name for 1st ticket');
		assert.equal(previewPageObject.entityCards.objectAt(1).groupName, 'Group 1', 'should render group name for 2nd ticket');
	});

	test('should render tickets without responder or group', async function (assert) {
		this.server.createList('ticket', 1);
		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');

		assert.equal(previewPageObject.entityCards.length, 1, 'should render 1 ticket cards without assignment');
		assert.equal(previewPageObject.entityCards.objectAt(0).agentName, 't:fs.common.none:()', 'should render none for agent name');
		assert.equal(previewPageObject.entityCards.objectAt(0).groupName, 't:fs.common.none:()', 'should render none for group name');
	});
	test('should show work schedule agents when availability is true', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.availability', true);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');

		assert.ok(previewPageObject.ruleExecutor.workScheduleRule.isVisible, 'Work schedule rule should be visible when availability is true');
		assert.notOk(previewPageObject.ruleExecutor.workspaceAgentsRule.isVisible, 'Workspace agents rule should not be visible when availability is true');
	});

	test('should show workspace agents when availability is false', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.availability', false);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');

		assert.ok(previewPageObject.ruleExecutor.workspaceAgentsRule.isVisible, 'Workspace agents rule should be visible when availability is false');
		assert.notOk(previewPageObject.ruleExecutor.workScheduleRule.isVisible, 'Work schedule rule should not be visible when availability is false');
	});

	test('should not show skill rule when skill score is 0', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 0);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');

		assert.notOk(previewPageObject.ruleExecutor.skillRule.isVisible, 'Skill rule should not be visible when score is 0');
	});

	test('should show skill rule with 100 score when load is false', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 100);
		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 0);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');

		assert.ok(previewPageObject.ruleExecutor.skillRule.isVisible, 'Skill rule should be visible when score is 100');
		assert.notOk(previewPageObject.ruleExecutor.loadRule.isVisible, 'Load rule should not be visible when score is 0');
	});

	test('should show skill rule with 30 score and load rule with 70 score', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 30);
		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 70);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');

		assert.ok(previewPageObject.ruleExecutor.skillRule.isVisible, 'Skill rule should be visible when score is 30');
		assert.ok(previewPageObject.ruleExecutor.loadRule.isVisible, 'Load rule should be visible when score is 70');
	});

	test('should not show load rule when load score is 0', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 0);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		assert.notOk(previewPageObject.ruleExecutor.loadRule.isVisible, 'Load rule should not be visible when score is 0');
	});

	test('should show the load rule all agents details when click on view details', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 70);
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 30);
		await render(hbs`
            <Admin::AssignmentPolicies::Preview 
                @previewConfig={{this.previewConfig}}
                @toggleModal={{fn (mut this.showModal) false}}
                @closePreview={{fn (mut this.showModal) false}}
            />
        `);
		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		await previewPageObject.ruleExecutor.loadRule.viewDetails();
		assert.ok(previewPageObject.ruleExecutor.loadRule.isVisible, 'Load rule should be visible when click on view details');
		assert.equal(previewPageObject.ruleExecutor.loadRule.availableAgents.length, 3, 'Load rule should show 3 agents');
	});

	test('should show agents count and selected agent details for all the configured rules', async function (assert) {
		this.server.createList('ticket', 2);
		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 70);
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 30);
		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);
		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		assert.equal(previewPageObject.ruleExecutor.workScheduleRule.headerTitleText, 't:fs.assignment_policies.preview_policy.work_schedule_agents.available_count:("count":3)', 'work_schedule rule should show available count');
		assert.equal(previewPageObject.ruleExecutor.loadRule.headerTitleText, 't:fs.assignment_policies.preview_policy.load.available_count:("count":3)', 'load rule should show available count');
		assert.equal(previewPageObject.ruleExecutor.skillRule.headerTitleText, 't:fs.assignment_policies.preview_policy.skill.available_count:("count":3)', 'skill rule should show available count');

		const expectedAgent = this.server.db.agents[0];

		assert.equal(previewPageObject.selectedAgent.name, expectedAgent.name, 'selected agent name should be visible');
		assert.equal(previewPageObject.selectedAgent.email, expectedAgent.email, 'selected agent email should be visible');

		// selected agent load details
		const expectedBandwidth = `${Math.floor((expectedAgent.available_bandwidth * 100) / expectedAgent.limit)}`
		assert.true(previewPageObject.selectedAgent.load.isVisible, 'selected agent load should be visible');
		assert.equal(previewPageObject.selectedAgent.load.bandwidthInPercent, `${expectedBandwidth}%`, 'selected agent load bandwidth percentage should be visible');

		// selected agent skill details
		const expectedProficiency = PROFICIENCY_LEVELS.find(level => level.value === expectedAgent.skill.proficiency);
		assert.true(previewPageObject.selectedAgent.skill.isVisible, 'selected agent skill should be visible');
		assert.equal(previewPageObject.selectedAgent.skill.proficiency, `t:${expectedProficiency.label}:()`, 'selected agent skill proficiency should be visible');
		// selected agent work schedule details
		assert.true(previewPageObject.selectedAgent.workSchedule.isVisible, 'selected agent work schedule should be visible');
		assert.equal(previewPageObject.selectedAgent.workSchedule.name, expectedAgent.work_schedule.name, 'selected agent work schedule name should be visible');
	});

	test('should show no match found when both load and skill ids return empty and load score is greater than 0', async function (assert) {
		this.server.createList('ticket', 2);
		let response = {
			filters: {
				available: { count: 0 },
				load: { ids: [] },
				skill: { ids: [] }
			},
			selected_agent: null,
			meta: {
				agents: []
			}
		};

		this.server.post('/api/_/ws/:workspaceId/assignment-policies/preview', () => {
			return response
		}, 200);

		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 70);
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 30);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		assert.ok(previewPageObject.ruleExecutor.loadRule.isVisible, 'Load rule should be visible when load ids are empty but score > 0');
		assert.equal(previewPageObject.ruleExecutor.workScheduleRule.headerTitleText, 't:fs.assignment_policies.preview_policy.work_schedule_agents.no_match_found:()', 'work_schedule rule should show no match found');
		assert.ok(previewPageObject.ruleExecutor.skillRule.isVisible, 'Skill rule should be visible when skill ids are empty but score > 0');
		assert.equal(previewPageObject.ruleExecutor.loadRule.headerTitleText, 't:fs.assignment_policies.preview_policy.load.no_match_found:()', 'Load rule should show no match found');
		assert.equal(previewPageObject.ruleExecutor.skillRule.headerTitleText, 't:fs.assignment_policies.preview_policy.skill.no_match_found:()', 'Skill rule should show no match found');
		assert.true(previewPageObject.selectedAgent.emptyState.isVisible, 'selected agent empty state should be visible');
		assert.equal(previewPageObject.selectedAgent.emptyState.message, 't:fs.assignment_policies.preview_policy.selected_agent.not_found:()', 'selected agent empty state message should be visible');
	});

	test('should show no match found workspace agents', async function (assert) {
		this.server.createList('ticket', 2);
		let response = {
			filters: {
				available: { count: 0 },
				load: { ids: [] },
				skill: { ids: [] }
			},
			selected_agent: null,
			meta: {
				agents: []
			}
		};

		this.server.post('/api/_/ws/:workspaceId/assignment-policies/preview', () => {
			return response
		}, 200);
		this.set('previewConfig.policyConfig.data.assignment_config', {
			availability: false,
			load_score: 70,
			skill_score: 30
		});

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		assert.ok(previewPageObject.ruleExecutor.workspaceAgentsRule.isVisible, 'Workspace agents rule should be visible when availability is false');
		assert.equal(previewPageObject.ruleExecutor.workspaceAgentsRule.headerTitleText, 't:fs.assignment_policies.preview_policy.workspace_all_agents.no_match_found:("workspaceName":"HR Admin")', 'workspace agents rule should show no match found');
	});

	test('should render the ticket link in execution result', async function (assert) {
		this.server.createList('ticket', 2);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		assert.equal(previewPageObject.entityCards.objectAt(0).ticketLink.href, `/a/tickets/${this.server.db.tickets[0].id}`, 'ticket link should be visible');
	});

	test('should show search service unavailable empty state when search service is down', async function (assert) {
		// Mock error response with search_service field
		this.server.get('/api/_/tickets', () => {
			return new Response(503, {}, {
				errors: [{ field: 'search_service', message: 'Search service is unavailable' }]
			});
		});

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.empty-states');
		
		assert.ok(previewPageObject.emptyStates.isVisible, 'Empty state should be visible when search service is down');
		assert.equal(previewPageObject.emptyStates.message, 't:fs.assignment_policies.preview_policy.empty_states.search_service_unavailable:()', 'Should display search service unavailable message');
		assert.equal(previewPageObject.entityCards.length, 0, 'No ticket cards should be rendered when service is down');
	});

	test('should show empty ticket results state when no tickets are returned', async function (assert) {
		// Mock empty response
		this.server.get('/api/_/tickets', () => {
			return { tickets: [] };
		});

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.empty-states');
		
		assert.ok(previewPageObject.emptyStates.isVisible, 'Empty state should be visible when no tickets are returned');
		assert.equal(previewPageObject.emptyStates.message, 't:fs.assignment_policies.preview_policy.empty_states.ticket_list:()', 'Should display empty ticket list message');
		assert.equal(previewPageObject.entityCards.length, 0, 'No ticket cards should be rendered when empty');
	});

	test('should show flash message for general API errors', async function (assert) {
		const dangerFlash = spyFlashMessage("danger");
		
		// Mock general error response
		this.server.get('/api/_/tickets', () => {
			return new Response(500, {}, {
				errors: [{ field: 'general', message: 'Internal server error' }]
			});
		});

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);
		
		assert.ok(dangerFlash.calledOnce, 'Flash message should be called for general errors');
		assert.ok(dangerFlash.calledWith('t:fs.errors.something_went_wrong:()'), 'Should display generic error message');
		assert.equal(previewPageObject.emptyStates.message, 't:fs.assignment_policies.preview_policy.empty_states.ticket_list:()', 'Should display empty ticket list message');
	});

	test('should show empty state for preview API errors', async function (assert) {
		// Mock preview API error response
		this.server.post('/api/_/ws/:workspaceId/assignment-policies/preview', () => {
			return new Response(500, {}, {
				errors: [{ message: 'Preview service error' }]
			});
		});

		// Create a ticket and select it to trigger preview API call
		this.server.createList('ticket', 1);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.empty-states');
		
		assert.ok(previewPageObject.emptyStates.isVisible, 'Empty state should be visible for preview API errors');
		assert.equal(previewPageObject.emptyStates.message, 't:fs.assignment_policies.preview_policy.empty_states.fetch_preview_error:()', 'Should display preview fetch error message');
		assert.notOk(previewPageObject.ruleExecutor.isVisible, 'Preview configured rules should not be visible when preview API fails');
	});

	test('should render skill badge in selected ticket when skill feature is enabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_SKILLS_ENABLED);
		this.server.createList('ticket', 2, 'withSkills');
		this.set('previewConfig.policyConfig.data.assignment_config.skill_score', 100);
		this.set('previewConfig.policyConfig.data.assignment_config.load_score', 0);

		await render(hbs`
			<Admin::AssignmentPolicies::Preview 
				@previewConfig={{this.previewConfig}}
				@toggleModal={{fn (mut this.showModal) false}}
				@closePreview={{fn (mut this.showModal) false}}
			/>
		`);

		await waitFor('.preview-entity-card');
		await previewPageObject.entityCards.objectAt(0).click();
		assert.ok(previewPageObject.skillBadge.isVisible, 'Skill badge should be visible when skill feature is enabled');
	});
});
