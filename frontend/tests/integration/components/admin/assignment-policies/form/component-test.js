import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor, triggerKeyEvent } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import formObj from 'freshservice/tests/pages/admin/assignment-policies/form';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { drag } from 'ember-sortable/test-support/helpers';
import previewPageObject from 'freshservice/tests/pages/admin/assignment-policies/preview';
import ManageSkillsList from 'freshservice/tests/pages/components/admin/manage-skills/list';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	temp_features: []
};

const ENTERPRISE_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	subscription: {
		subscription_plan: 'Enterprise'
	},
	hasTempFeature: (feature) => feature === 'itsm_irp_agent_skills',
	hasFeature: (feature) => feature === 'skill_based_routing',
};

const PRO_PLAN_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	subscription: {
		subscription_plan: 'Pro'
	},
	hasTempFeature: (feature) => feature === 'itsm_irp_agent_skills',
	hasFeature: (feature) => feature === 'skill_based_routing',
	freddyAgentSkillState: 'COMPLETED',
	isAgentSkillDataConfigured: true

}

const USER_WITH_GLOBAL_PERMISSION = {
	privileges: ['admin_tasks'],
};

const USER_WITHOUT_GLOBAL_PERMISSION = {
	privileges: [],
	userData: {
		privileged_workspaces: {
			'admin_tasks': [2] // Only workspace permission, no global (1)
		}
	}
};

const ENTERPRISE_ACCOUNT_WITH_FREDDY = {
	...ENTERPRISE_ACCOUNT,
	isFreddyAgentSkillEnabled: true,
	freddyAgentSkillState: 'COMPLETED',
	isAgentSkillDataConfigured: true
};

const TEST_USER = {
	privileges: ['manage_agent_workschedule', 'edit_assignment_policies']
}

const MOCKED_AGENTS_GROUPS = {
	agents: [
		{
			id: 30,
			name: 'Test Agent 30',
			email: 'test.agent30@yopmail.com',
			deleted: false,
			member_of: [1, 2],
			group_ids: [1, 2],
			workspace_ids: [1],
			business_agent: false
		}
	],
	groups: [
		{ id: 1, name: "Group 1", agent_ids: [30], workspace_id: 1 },
		{ id: 2, name: "Group 2", agent_ids: [30], workspace_id: 1 },
	]
}
const TEST_ACCOUNT_WITH_SKILLS = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	isAgentSkillDataConfigured: true,
	subscription: {
		subscription_plan: 'Enterprise'
	},
	temp_features: ['itsm_irp_agent_skills'],
	features: ['skill_based_routing']
};

module('Integration | Component | admin/assignment-policies/form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('agents');
		this.server.loadFixtures('agents_groups');
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.server.get('/api/_/bootstrap/agents_groups', () => {
			return MOCKED_AGENTS_GROUPS
		});
		this.agentsGroups = this.owner.lookup('service:agents-groups');
		await this.agentsGroups.taskInstance;
	});

	test('Should user fill the form and save it', async function(assert) {
		const successFlash = spyFlashMessage("success");
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		await formObj.nameInput('My New Policy');
		await formObj.addDescButton();
		await formObj.descriptionInput('This is a test policy description.');
		await formObj.filterAddbtn();
		// selecting the parent field(ex: tickets)
		await formObj.clickFirstOption();
		// selecting the field (ex: status)
		await formObj.clickFirstOption();
		// selecting the condition (ex: is)
		await formObj.clickFirstOption();
		await formObj.clickSelectedField();
		await formObj.triggerDropdown();
		// selecting the value (ex: open)
		await formObj.clickFirstOption();
		// enabling the load toggle
		await formObj.clickLoadToggle();
		await formObj.saveButton.click();
		assert.ok(successFlash.calledOnce, 'Success message was shown');
	});

	test('SHould cancel and transition back', async function(assert) {
		this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		await formObj.cancelButton.click();
		assert.true(this.router.transitionTo.calledOnce, 'Cancel action triggered');
	});

	test('Should load the policy details in edit form', async function(assert) {
		const successFlash = spyFlashMessage("success");
		await render(hbs`<Admin::AssignmentPolicies::Form @isEditForm={{true}} @module="ticket" />`);
		assert.equal(formObj.nameText, 'Test Policy', 'Policy name is loaded');
		assert.equal(formObj.descText, 'Test Desc', 'Policy description is loaded');
		await formObj.saveButton.click();
		assert.ok(successFlash.calledOnce, 'Success message was shown');
	});

	test('Should shows error message when save fails', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.post('/api/_/assignment-policies', {} , 500);

		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		await formObj.nameInput('Fail Policy');
		await formObj.filterAddbtn();
			// selecting the parent field(ex: tickets)
		await formObj.clickFirstOption();
		await formObj.clickParentFieldBackBtn();

		await formObj.clickDltFieldRow();
		await formObj.filterAddbtn();
		// selecting the parent field(ex: tickets)
		await formObj.clickFirstOption();
		// selecting the field (ex: status)
		await formObj.clickFirstOption();
		// selecting the condition (ex: is)
		await formObj.clickFirstOption();

		await formObj.saveButton.click();
		assert.true(formObj.filterFieldErrorMsg, 'Error message is shown for filter field');

		await formObj.triggerDropdown();
		// selecting the value (ex: open)
		await formObj.clickFirstOption();
		await formObj.clickAllAgents();
		await formObj.saveButton.click();
		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Should shows error message when loading policy fails with 404', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		this.server.get('/api/_/assignment-policies/:id', { code: 'invalid_id' } , 404);

		await render(hbs`<Admin::AssignmentPolicies::Form @isEditForm={{true}} @module="ticket" />`);
		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
		assert.true(this.router.transitionTo.calledOnce, 'Transition to index page');
	});

	test('Should show error when filter fields fetch fails', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.get('/api/_/assignment-policies/filter_component_source_data', {}, 500);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		assert.ok(dangerFlash.calledOnce, 'Error message displayed on filter fields fetch failure');
	});

	test('Should show the manage settings modal when manage settings button is clicked', async function(assert) {
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		await formObj.clickManageSettingsBtn();
		assert.ok(formObj.isSettingsModalOpen, 'Manage settings modal is opened');
	});

	test('Should show skill when account is Enterprise with agent skills feature', async function(assert) {
		stubCurrentAccount(ENTERPRISE_ACCOUNT);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		assert.ok(formObj.skillToggle.isVisible, 'Skill toggle is visible for Enterprise account with agent skills feature');
	});

	test('Should disable skill setting when admin turned off skill feature', async function(assert) {
		const ENTERPRISE_ACCOUNT_SKILL_OFF = {...ENTERPRISE_ACCOUNT,
			isFreddyAgentSkillEnabled: false,
			freddyAgentSkillState: 'COMPLETED',
		};
		stubCurrentAccount(ENTERPRISE_ACCOUNT_SKILL_OFF);
		stubCurrentUser(USER_WITH_GLOBAL_PERMISSION);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);	
		assert.ok(formObj.skillToggle.isVisible, 'Skill toggle is visible for Enterprise account with agent skills feature');
		assert.ok(formObj.skillToggle.isDisabled, 'Skill toggle is disabled when Freddy does not have enough tickets to learn');

		await formObj.gotoButton.click();
		assert.ok(formObj.gotoButton.isVisible, 'Go to button is visible');
	});

	test('Should disable skill setting when freddy is identifying the skills', async function(assert) {
		const FREDDY_SKILL_IN_PROGRESS = {...ENTERPRISE_ACCOUNT,
			isFreddyAgentSkillEnabled: true,
			freddyAgentSkillState: 'IN_PROGRESS',
		};
		stubCurrentAccount(FREDDY_SKILL_IN_PROGRESS);
		stubCurrentUser(USER_WITH_GLOBAL_PERMISSION);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		
		// Test UI state - this will naturally trigger the service methods
		assert.ok(formObj.skillToggle.isVisible, 'Skill toggle is visible for Enterprise account with agent skills feature');
		assert.ok(formObj.skillToggle.isDisabled, 'Skill toggle is disabled when Freddy is identifying skills');
		
	});

	test('Should disable skill setting when freddy does not have enough tickets to learn', async function(assert) {
		const FREDDY_SKILL_NOT_ENOUGH_TICKETS = {...ENTERPRISE_ACCOUNT,
			isFreddyAgentSkillEnabled: false,
			freddyAgentSkillState: 'NOT_ELIGIBLE',
		};
		stubCurrentAccount(FREDDY_SKILL_NOT_ENOUGH_TICKETS);
		stubCurrentUser(USER_WITH_GLOBAL_PERMISSION);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		
		// Test UI state - this will naturally trigger the service methods
		assert.ok(formObj.skillToggle.isVisible, 'Skill toggle is visible for Enterprise account with agent skills feature');
		assert.ok(formObj.skillToggle.isDisabled, 'Skill toggle is disabled when Freddy does not have enough tickets to learn');
		
	});

	test('Should disable skill setting when skill freddy feature turned off and user doesnt have global permission', async function(assert) {
		const FREDDY_SKILL_IN_PROGRESS = {...ENTERPRISE_ACCOUNT,
			isFreddyAgentSkillEnabled: false,
			freddyAgentSkillState: 'IN_PROGRESS',
		};
		stubCurrentAccount(FREDDY_SKILL_IN_PROGRESS);
		stubCurrentUser(USER_WITHOUT_GLOBAL_PERMISSION);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		assert.ok(formObj.skillToggle.isVisible, 'Skill toggle is visible for Enterprise account with agent skills feature');
		assert.ok(formObj.skillToggle.isDisabled, 'Skill toggle is disabled when Freddy is identifying skills');
	});

	test('Should disable drag handles when skill or load toggle is not active', async function(assert) {
		stubCurrentAccount(ENTERPRISE_ACCOUNT_WITH_FREDDY);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);
		
		// Initially both toggles are off, so drag handles should be disabled
		assert.equal(formObj.dragHandles.length, 2, 'Two drag handles are present');
		assert.equal(formObj.dragHandles[0].disabled, 'disabled', 'First drag handle is disabled when both toggles are off');
		assert.equal(formObj.dragHandles[1].disabled, 'disabled', 'Second drag handle is disabled when both toggles are off');
		
		// Enable load toggle only
		await formObj.clickLoadToggle();
		assert.equal(formObj.dragHandles[0].disabled, 'disabled', 'First drag handle is disabled when only load toggle is on');
		assert.equal(formObj.dragHandles[1].disabled, 'disabled', 'Second drag handle is disabled when only load toggle is on');
		
		// Enable skill toggle only (disable load)
		await formObj.clickLoadToggle(); // Turn off load
		await formObj.clickSkillToggle(); // Turn on skill
		assert.equal(formObj.dragHandles[0].disabled, 'disabled', 'First drag handle is disabled when only skill toggle is on');
		assert.equal(formObj.dragHandles[1].disabled, 'disabled', 'Second drag handle is disabled when only skill toggle is on');
		
		// Enable both toggles
		await formObj.clickLoadToggle(); // Turn on load
		assert.equal(formObj.dragHandles[0].disabled, null, 'First drag handle is enabled when both toggles are on');
		assert.equal(formObj.dragHandles[1].disabled, null, 'Second drag handle is enabled when both toggles are on');
	});

	test('Should calculate scores as 70:30 when reordering skill/load settings', async function(assert) {
		stubCurrentAccount(ENTERPRISE_ACCOUNT_WITH_FREDDY);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" @isEditForm={{false}} />`);
		
		// Fill required form fields
		await formObj.nameInput('My New Policy');
		await formObj.addDescButton();
		await formObj.descriptionInput('This is a test policy description.');
		
		// Set up filter conditions properly
		await formObj.filterAddbtn();
		// selecting the parent field(ex: tickets)
		await formObj.clickFirstOption();
		// selecting the field (ex: status)
		await formObj.clickFirstOption();
		// selecting the condition (ex: is)
		await formObj.clickFirstOption();
		await formObj.clickSelectedField();
		await formObj.triggerDropdown();
		// selecting the value (ex: open)
		await formObj.clickFirstOption();
		
		// Enable both toggles
		await formObj.clickLoadToggle();
		await formObj.clickSkillToggle();
		await drag('mouse', '.skill-wrp .btn-drag.handle', () => ({
			dy: -50, // Move up
			dx: 0
		}));
		await settled();
		
		let reorderedPayload;
		this.server.post('/api/_/assignment-policies', (schema, request) => {
			reorderedPayload = JSON.parse(request.requestBody);
			return { success: true };
		});
		
		await formObj.saveButton.click();
		
		// Verify reordered scores (skill first, so 30:70)
		assert.equal(reorderedPayload?.data.assignment_config.load_score, 30, 'Load score is 30 when skill is first');
		assert.equal(reorderedPayload?.data.assignment_config.skill_score, 70, 'Skill score is 70 when skill is first');
	});

	test('Should order the setting based on scores', async function(assert) {	
		this.server.get('/api/_/assignment-policies/:id', async () => ({
			meta: {
				department_id: { 2 : 'Test Team' },
				locations: { 1 : 'Test Location', 2: 'Test Location 2' },email: { 1 : 'Test requester'}
			},
			policies: {
				name: 'Test Policy',
				description: 'Test Desc',
				data: {assignment_config: {availability: true, load_score: 30, skill_score: 70},
					conditions: { all: [
						{
							name: 'department_id',
							operator: 'is',
							value: 2,
							evaluate_on: 'ticket',
						},
						{
							name: 'gf_lf_bigint_01',
							operator: 'includes',
							value: ['1' , '2'],
							evaluate_on: 'ticket',
							data_source: 'locations',
						}
					]
					},
				},
			},
		}));

	stubCurrentAccount(ENTERPRISE_ACCOUNT_WITH_FREDDY);
		await render(hbs`<Admin::AssignmentPolicies::Form @isEditForm={{true}} @module="ticket" />`);
		assert.equal(formObj.nameText, 'Test Policy', 'Policy name is loaded');
		assert.equal(formObj.descText, 'Test Desc', 'Policy description is loaded');

		assert.equal(formObj.settingWrp.length, 2, 'Should have 2 settings');

	});

	test('Should show skills under manage section', async function (assert) {			
		stubCurrentAccount(TEST_ACCOUNT_WITH_SKILLS);
		stubCurrentUser({
			hasAbility: (ability) => {
				const allowedAbilities = ['manage_agent_skills', 'manage_agent_workschedule', 'manage_agent_load', 'edit_assignment_policies'];
				return allowedAbilities.includes(ability);
			}
		});
		await render(hbs`<Admin::AssignmentPolicies::Form />`);
		await formObj.nameInput('My New Policy');

		assert.ok(ManageSkillsList.manageSettings.length > 2, 'Skills section is present in manage section');
		await ManageSkillsList.manageSettings[2].clickManageButton();
		assert.ok(ManageSkillsList.manageAgentSlider.isVisible, 'Manage skills slider is visible');
	});	

	test('Should not show skills under manage section when skill feature flag is disabled', async function (assert) {
		stubCurrentUser({ 
			hasAbility: (ability) => {
				const allowedAbilities = ['manage_agent_workschedule', 'manage_agent_load', 'edit_assignment_policies'];
				return allowedAbilities.includes(ability);
			}
		});
		await render(hbs`<Admin::AssignmentPolicies::Form />`);
		await formObj.nameInput('My New Policy');

		assert.strictEqual(ManageSkillsList.manageSettings.length, 2, 'Skills section is not present in manage section');
	});

	test('should show policy preview slider when preview button is clicked with valid conditions', async function(assert) {
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);

		// Set up valid form data
		await formObj.nameInput('Test Policy');
		await formObj.filterAddbtn();
		await formObj.clickFirstOption(); // parent field
		await formObj.clickFirstOption(); // field
		await formObj.clickFirstOption(); // condition
		await formObj.clickSelectedField();
		await formObj.triggerDropdown();
		await formObj.clickFirstOption(); // value

		// Click preview button
		await formObj.previewPolicyBtn();

		assert.ok(formObj.isPolicyPreviewOpen, 'Policy preview slider should be visible');
	});

	test('should not show policy preview slider when preview button is clicked without filter conditions', async function(assert) {
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);

		// Set only name but no filter conditions
		await formObj.nameInput('Test Policy');

		// Click preview button
		await formObj.previewPolicyBtn();

		assert.notOk(formObj.isPolicyPreviewOpen, 'Policy preview slider should not be visible without filter conditions');
		assert.true(formObj.emptyConditionError.isVisible, 'show empty condition error');
	});

	test('should close policy preview slider when close action is triggered', async function(assert) {
		this.server.createList('agent', 5, 'withSkills', 'withLoadBandwidth', 'withWorkSchedule', {
			preview_policy: true
		});
		this.server.createList('ticket', 2);
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" />`);

		// Set up valid form data
		await formObj.nameInput('Test Policy');
		await formObj.filterAddbtn();
		await formObj.clickFirstOption(); // parent field
		await formObj.clickFirstOption(); // field
		await formObj.clickFirstOption(); // condition
		await formObj.clickSelectedField();
		await formObj.triggerDropdown();
		await formObj.clickFirstOption(); // value

		// Open preview
		await formObj.previewPolicyBtn();

		await waitFor('.preview-entity-card');
		assert.ok(previewPageObject.modal.isVisible, 'Policy preview slider should be visible');
		assert.equal(previewPageObject.entityCards.length, 2, 'should render 2 ticket cards');
		// click on the ticket cards
		await previewPageObject.entityCards.objectAt(0).click();
		await waitFor('.preview-configured-rules');
		// Close preview
		await previewPageObject.modal.close();
		assert.notOk(previewPageObject.modal.isVisible, 'Policy preview slider should be closed');
	});

	test('Should not trigger any event on tab key press event on condition-filter-section when it is disabled', async function(assert) {
		stubCurrentUser({
            privileges: ['manage_agent_workschedule', 'manage_agent_load']
        });
		await render(hbs`<Admin::AssignmentPolicies::Form @module="ticket" @isEditForm={{true}} />`);
		// Trigger tab key event on the condition filter section
		await triggerKeyEvent('.condition-filter-section', 'keydown', 'Tab');		
		// Assert that the component handled the key events without errors
		assert.true(formObj.disabledConditionFilterSection, 'Condition filter section is disabled');
	});

	test('should not allow editing the policy and display a banner information when the account is downgraded', async function (assert) {
		this.server.get('/api/_/assignment-policies/:id', async () => ({
			meta: {
				department_id: { 2: 'Test Team' },
				locations: { 1: 'Test Location', 2: 'Test Location 2' }, email: { 1: 'Test requester' }
			},
			policies: {
				name: 'Test Policy',
				description: 'Test Desc',
				deactivated: true,
				data: {
					assignment_config: { availability: true, load_score: 30, skill_score: 70 },
					conditions: {
						all: [
							{
								name: 'department_id',
								operator: 'is',
								value: 2,
								evaluate_on: 'ticket',
							},
							{
								name: 'gf_lf_bigint_01',
								operator: 'includes',
								value: ['1', '2'],
								evaluate_on: 'ticket',
								data_source: 'locations',
							}
						]
					},
				},
			},
		}));
		const TEST_ACCOUNT = { ...PRO_PLAN_ACCOUNT, isFreddyAgentSkillEnabled: true };
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<Admin::AssignmentPolicies::Form @isEditForm={{true}} @module="ticket" />`);
		assert.ok(formObj.deactivatedPolicyBanner, 'banner is visible');
		assert.notOk(formObj.saveButton.isVisible, 'page is not editable');
	});

	test('should not allow editing the policy and display a banner information when the skill feature is disabled', async function (assert) {
		this.server.get('/api/_/assignment-policies/:id', async () => ({
			meta: {
				department_id: { 2: 'Test Team' },
				locations: { 1: 'Test Location', 2: 'Test Location 2' }, email: { 1: 'Test requester' }
			},
			policies: {
				name: 'Test Policy',
				description: 'Test Desc',
				deactivated: true,
				data: {
					assignment_config: { availability: true, load_score: 30, skill_score: 70 },
					conditions: {
						all: [
							{
								name: 'department_id',
								operator: 'is',
								value: 2,
								evaluate_on: 'ticket',
							},
							{
								name: 'gf_lf_bigint_01',
								operator: 'includes',
								value: ['1', '2'],
								evaluate_on: 'ticket',
								data_source: 'locations',
							}
						]
					},
				},
			},
		}));
		const TEST_ACCOUNT = { ...ENTERPRISE_ACCOUNT_WITH_FREDDY, isFreddyAgentSkillEnabled: false };
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<Admin::AssignmentPolicies::Form @isEditForm={{true}} @module="ticket" />`);
		assert.ok(formObj.deactivatedPolicyBanner, 'banner is visible');
		assert.notOk(formObj.saveButton.isVisible, 'page is not editable');
	});

	test('should not allow editing the policy and display a banner information when the skill migration in progress', async function (assert) {
		this.server.get('/api/_/assignment-policies/:id', async () => ({
			meta: {
				department_id: { 2: 'Test Team' },
				locations: { 1: 'Test Location', 2: 'Test Location 2' }, email: { 1: 'Test requester' }
			},
			policies: {
				name: 'Test Policy',
				description: 'Test Desc',
				deactivated: true,
				data: {
					assignment_config: { availability: true, load_score: 30, skill_score: 70 },
					conditions: {
						all: [
							{
								name: 'department_id',
								operator: 'is',
								value: 2,
								evaluate_on: 'ticket',
							},
							{
								name: 'gf_lf_bigint_01',
								operator: 'includes',
								value: ['1', '2'],
								evaluate_on: 'ticket',
								data_source: 'locations',
							}
						]
					},
				},
			},
		}));
		const TEST_ACCOUNT = { ...ENTERPRISE_ACCOUNT_WITH_FREDDY, isAgentSkillDataConfigured: false };
		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<Admin::AssignmentPolicies::Form @isEditForm={{true}} @module="ticket" />`);
		assert.ok(formObj.deactivatedPolicyBanner, 'banner is visible');
		assert.notOk(formObj.saveButton.isVisible, 'page is not editable');
	});
});
