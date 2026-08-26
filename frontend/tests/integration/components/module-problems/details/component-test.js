import { hbs } from 'ember-cli-htmlbars';
import { module, test } from 'qunit';
import { triggerKeyDown } from 'ember-keyboard';
import { selectChoose } from 'ember-power-select/test-support';
import { render, triggerEvent, settled, click, waitUntil, waitFor } from '@ember/test-helpers';
import { clickTrigger as ebdClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';

import sinon from 'sinon';
import Response from "ember-cli-mirage/response";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// pages
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import SummaryComponent from 'freshservice/tests/pages/components/module-problems/details/summary';
import QuickActions from 'freshservice/tests/pages/components/module-problems/details/quick-actions';
import PropertyForm from 'freshservice/tests/pages/components/module-problems/details/property-form';
import TimeEntry from 'freshservice/tests/pages/components/app-components/time-entries/time-entries';
import Associations from 'freshservice/tests/pages/components/module-tickets/associations';
import NotePage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/notes';
import AdjacentItemsPage from 'freshservice/tests/pages/components/app-components/tcpr-common/adjacent-items';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-problems/details/property-form';
import ProblemDetails from 'freshservice/tests/pages/components/module-problems/details/tabs/details';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { camelize } from '@ember/string';
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';

const USER_WITH_EDIT_PROBLEM = {
	privileges: ['view_problems', 'edit_problems'],
	scoped_privileges: { 0: ['view_problems', 'edit_problems', 'view_time_entries'], 1: [], 2: [], 3: [] },
	preferences: { shortcuts_enabled: true }
}

const USER_WITH_DELETE_PROBLEM = {
	privileges: ['view_problems', 'delete_problems'],
	scoped_privileges: { 0: ['view_problems', 'delete_problems'], 1: [], 2: [], 3: [] },
	preferences: { shortcuts_enabled: true }
}

const TEST_ACCOUNT = {
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules', 'business_rules'],
	isFreshidV2Account: true,
	installedApps: {
		freshrelease: true
	},
	subscription: {
		subscription_plan: 'Enterprise'
	}
};

const TEST_USER = {
	isAdmin: true,
	scoped_privileges: { 0: ['edit_problems', 'view_changes', 'view_problems', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'view_solutions', 'publish_solution', 'manage_problem_tasks', 'edit_problem_tasks_dependency', 'reorder_problem_tasks'], 1: [], 2: [], 3: [] },
	privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'edit_problems', 'view_changes', 'view_problems', 'create_changes', 'create_problems', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'view_projects', 'view_solutions', 'publish_solution'],
	language: 'en',
	preferences: { shortcuts_enabled: true },
	userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
}

const CLOSURE_RULE_FAILURE_RESP = {
	errors: [
		{
			code: "violated_closure_rules",
			description: {
				"check_problem_time_tracker": "A time entry should be added",
				"check_problem_incompleted_tasks": "All associated tasks should be completed",
				"check_analysis_completed": "Analysis section (includes Root Cause, Impact and Symptom) should be filled",
				"check_workaround_or_solution_added": "Workaround / Solution should be added"
			},
			message: "Closure rules violated"
		}
	]
}

module('Integration | Component | module-problems/details', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.moduleFieldsService = this.owner.lookup('service:moduleFields');

		this.server.loadFixtures('users');
		this.server.loadFixtures('problems');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agents_groups');

		const mockProblem = await this.store.findRecord('problem', 1, { include : 'requester' });
		this.model = mockProblem;
		this.quickActions = QuickActions.quickActions;

		this.router = this.owner.lookup('service:router');
		this.router.set('transitionTo', () => { /*Do Nothing*/ });
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
		this.owner.unregister('service:moduleFields');
	});

	async function renderComponent() {
		await render(hbs`<ModuleProblems::Details @model={{this.model}}/>`);
	}

	test('Should associate project via quick actions dropdown', async function(assert) {
		let successFlash = spyFlashMessage('success');
		let dangerFlash = spyFlashMessage('danger');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await document.querySelector('#tab_associations')?.click();

		// project
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(2).openAssociationModalForEntity();
		assert.ok(Associations.modals.projectModalVisible);
		await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		assert.ok(successFlash.calledOnce);
		assert.notOk(dangerFlash.called);
	});

		test('Should associate project task via quick actions dropdown', async function(assert) {
		let successFlash = spyFlashMessage('success');
		let dangerFlash = spyFlashMessage('danger');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent();
		// project task
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(3).openAssociationModalForEntity();
		assert.ok(Associations.modals.projectTaskModalVisible);
		await Associations.changeToExistingEntitiesSection();
		await selectChoose('#projectDropdownList', '.ember-power-select-option', 1);
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		assert.ok(successFlash.calledOnce);
		assert.notOk(dangerFlash.called);
	});

	test('Should associate & dissociate change via quick actions dropdown', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		let successFlash = spyFlashMessage('success');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await document.querySelector('#tab_associations')?.click();
		// change
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
		assert.ok(Associations.modals.changeModalVisible);

		await FormFields.selectSingle('changeType', '1');
		await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
		await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"), '#new-change-form');
		await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"), '#new-change-form');
		await Associations.fillCfTextField('Custom text');
		await Associations.fillCfParaField('Custom para');
		await Associations.toggleCfCheckboxField();
		await FormFields.selectSingle('priority', '1', '.new-change-form');

		await click('.new-change-submit-btn')

		assert.ok(successFlash.calledOnce);
		assert.equal(Associations.currentlyAssociated.cardCount, 1);

		await Associations.currentlyAssociated.cards.objectAt(0).detachItem();

		let detachModal = document.querySelector('.detach-confirm-modal');
		assert.ok(detachModal, 'Detach Confirmation Model visible');

		await click('.detach-confirm-modal .btn-primary');
		assert.equal(Associations.currentlyAssociated.cardCount, 0);


		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
		assert.ok(Associations.modals.changeModalVisible);
		await Associations.changeToExistingEntitiesSection();
		await Associations.associateCheckBoxes.objectAt(0).select();
		await Associations.linkExistingEntity();
		assert.ok(successFlash.calledTwice, 'Associated Existing ticket');
	});

	test('BR on Planning Fields : Should be able to verify planning fields br validation and create a new change and associate that to problem', async function(assert) {
		let successFlash = spyFlashMessage('success');

		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 1, // Global workspace
			condition_data: { all: null },
			action_data: {
				action: [ { name: ['change_reason'], property: 'mandate' } ]
			}
		});

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await document.querySelector('#tab_associations')?.click();
		// change
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
		assert.ok(Associations.modals.changeModalVisible, 'Change modal is visible');
		
		await FormFields.selectSingle('changeType', '1');
		await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
		await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"), '#new-change-form');
		await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"), '#new-change-form');
		await FormFields.selectSingle('priority', '1', '.new-change-form');

		await click('.new-change-submit-btn')
		
		assert.ok(successFlash.calledOnce, 'Change created successfully');
		assert.equal(Associations.currentlyAssociated.cardCount, 1, 'Change associated to problem');
	});

	test('Should show Status and Due By as sticky when the sidebar is scrolled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent();

		assert.notOk(SummaryComponent.QAStatusVisible, 'Quick Action Status should be hidden');

		await triggerEvent('#widgets-sidebar', 'scroll');

		const toggleEvent = new CustomEvent('sidebarStatusToggle', { detail: { shouldToggle: true } });
		document.querySelector('.tcpr-summary-and-actions').dispatchEvent(toggleEvent);

		assert.ok(SummaryComponent.QAStatusVisible, 'Quick Action Status should be visible');
		assert.equal(SummaryComponent.QAStatusName, this.model.statusName, 'Status name should match');
		assert.equal(SummaryComponent.QADueByValue, 'Thu, 1 Jun 2023, 4:15 PM', 'Due by value should match as in the problem');
	});

	test('Should throw error toaster on solution load api failure', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		let errorToaster = spyFlashMessage('danger');
		this.server.get('/api/_/problems/:id/solutions', {}, 500);

		await renderComponent();

		assert.ok(errorToaster.calledOnce, 'Solution api failure throws error toaster');
	})

	test('Should be able to close problem from quick action', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_text: { required_for_closure: true },
				custom_paragraph: { required_for_closure: true },
				custom_number: { required_for_closure: true },
				custom_checkbox: { required_for_closure: true },
			}
		}

		const successFlash = spyFlashMessage('success');
		const expectedFlash = this.intl.t('fs.problems.details.close_success_message');

		stubCurrentUser(USER_WITH_EDIT_PROBLEM);

		await renderComponent();

		await this.quickActions.clickMoreBtn();
		await this.quickActions.clickCloseBtn();

		const problemFieldsRequiredForClose = this.store.peekAll('problemFormField').filter(({requiredForAgents, requiredForClosure}) => (requiredForAgents || requiredForClosure));
		assert.equal(PropertyForm.errorFieldCount, problemFieldsRequiredForClose.length, 'When tried to close via quick actions, errors are shown for required fields');

		await PropertyForm.fillCustomText('para');
		await PropertyForm.fillCustomPara('text');
		await PropertyForm.toggleCustomCheckBox();
		await PropertyForm.fillCustomNumber('123');
		assert.notOk(PropertyForm.errorFieldCount, 'All Mandate fields are filled');

		await this.quickActions.clickMoreBtn();
		await this.quickActions.clickCloseBtn();
		assert.ok(successFlash.calledOnceWithExactly(expectedFlash), 'Problem Closed successFully');
	});

	test('should show proper error message when closing problem, which has closure rules requirements that are not met', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		this.server.put('/api/_/problems/:id', () => {
			return new Response(400, {}, CLOSURE_RULE_FAILURE_RESP);
		});
		const failureFlash = spyFlashMessage('danger');

		stubCurrentUser(USER_WITH_EDIT_PROBLEM);
		await renderComponent();

		await PropertyForm.fillCustomText('para');
		await PropertyForm.fillCustomPara('text');
		await PropertyForm.toggleCustomCheckBox();
		await PropertyForm.fillCustomNumber('123');


		await this.quickActions.clickMoreBtn();
		await this.quickActions.clickCloseBtn();

		assert.ok(failureFlash.calledOnce, 'Closure rule failure toaster is shown when setup and is failing when update a problem');
	});

	test('Should show deleted problem details page and then restore successfully', async function (assert) {
		const successFlash = spyFlashMessage('success');

		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });

		stubCurrentUser(USER_WITH_DELETE_PROBLEM);
		await renderComponent();

		assert.notOk(SummaryComponent.summaryExists, 'Problem deleted state - Summary in sidebar doesn\'t exists');

		await this.quickActions.clickMoreBtn();
		await this.quickActions.clickRestoreBtn();
		await settled();

		assert.ok(successFlash.calledOnce, 'Problem restored successFully');
	});

	test('Should show time entry widget in toggled state', async function (assert) {
		this.server.create('time-entry', { note: 'TIMER 1', executed_at: '2023-05-12T16:00:44+05:30', time_spent: '01:00:00' },
			'withAgent', 'asBillable');

		stubCurrentUser(USER_WITH_EDIT_PROBLEM);

		await renderComponent();

		// Expand accordion
		await TimeEntry.toggleAccordion();

		assert.strictEqual(TimeEntry.accordionContent.validState.list.count, 1, '(Accordion expanded) Total of 1 time entry card is present');
	});

	test('Should trigger shortcut for notes and tasks', async function (assert) {
		stubCurrentUser(USER_WITH_EDIT_PROBLEM);
		let spyNote = sinon.spy();
		let spyTask = sinon.spy();
		let PcrDetailsShortcutService = this.owner.factoryFor('service:keyboard-shortcuts.pcr-details');
		PcrDetailsShortcutService = PcrDetailsShortcutService.create();
		PcrDetailsShortcutService.context = { addNote: spyNote, addTask: spyTask };

		await renderComponent();

		await triggerKeyDown('n');
		await settled();
		assert.ok(spyNote.calledOnce);

		await triggerKeyDown('t');
		await settled();
		assert.ok(spyTask.calledOnce);
	});

	test('should be able to move problem for workspace enabled accounts', async function(assert) {
		let successToaster = spyFlashMessage('success');
		const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		const privilegedWsIds = [8, 9, 11, 12];

		stubCurrentAccount({
			workspaceOrderedIds: sortedIds,
			temp_features: [],
			features: ['business_rules'],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
		});

		await this.store.findAll('workspace');
		stubCurrentUser({
			...USER_WITH_EDIT_PROBLEM,
			privileges: [...USER_WITH_EDIT_PROBLEM.privileges, 'create_problems', 'move_problems'],
			scoped_privileges: { 0: ['view_problems', 'edit_problems', 'view_time_entries', 'move_problems'], 1: [], 2: [], 3: [] },
			userData: { privileged_workspaces: { create_problems: privilegedWsIds, move_problems: privilegedWsIds } }
		});
		let wsList = this.store.peekAll('workspace');
		let finAdminWorkspace = wsList.findBy('id', '11');
		let moveableWs = wsList.toArray().filter(ws => privilegedWsIds.includes(parseInt(ws.id, 10)));

		let mockProblem = await this.store.findRecord('problem', 1, { include: 'requester' });
		mockProblem.set('workspaceId', 11);
		mockProblem.set('workspace', finAdminWorkspace);

		this.model = mockProblem;

		await renderComponent();

		await this.quickActions.clickMoreBtn();

		assert.ok(this.quickActions.moveActionExist, 'move button rendered');

		await this.quickActions.clickMoveBtn();

		await settled();

		assert.notEqual(wsList.toArray().length, moveableWs.length, 'workspaces are filtered to be shown in move modal');

		// Same pattern as alter-workspace component tests: formserv-field-name trigger, select by data-ws-id, submit (no count/selected-item assertions)
		const workspaceFieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
		const workspaceTriggerSelector = `[formserv-field-name="${workspaceFieldName}"] .ember-basic-dropdown-trigger`;
		await click(workspaceTriggerSelector);
		await click('.ember-power-select-option:nth-child(1)');
		await click('#move-form-submit > button');

		assert.ok(successToaster.calledOnce, 'Move success toaster shown');
	});

	test('should be able to open add note modal when the url has source_page query param', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				current_tab: 'notes',
				source_page: 'list'
			}
		};
		router.setupRouter();
		await renderComponent();

		assert.ok(NotePage.modalExists);
	});

	test('should be able to move to next problem using adjacents navigation', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		let adjacentActions = AdjacentItemsPage.actions;

		await renderComponent();
		await settled();

		await adjacentActions.clickNextItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	test('should be able to move to prev problem using adjacents navigation', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.model = await this.store.findRecord('problem', 2, { include: 'requester' });

		let adjacentActions = AdjacentItemsPage.actions;

		await renderComponent();
		await settled();

		await adjacentActions.clickPrevItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	test('Should not have adjacent navigation buttons if the problem is deleted', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });
		let adjacentActions = AdjacentItemsPage.actions;

		await renderComponent();
		await settled();

		assert.notOk(adjacentActions.prevItemBtnExist, 'Previous navigation button doesn\'t exists');
		assert.notOk(adjacentActions.nextItemBtnExist, 'Previous navigation button doesn\'t exists');
	});

	test('Should throw 500 for problems Tabs api', async function (assert) {
		stubCurrentUser(TEST_USER);
		this.server.get('/api/_/problems/:problem_id/tabs', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		await renderComponent();
		assert.ok(failureToastrSpy.calledOnce, 'Failure toaster message is shown for tabs api')
	});

	test('Should dissociate ticket via quick actions dropdown', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		this.server.createList('ticket', 5);

		await renderComponent();
		await click('#tab_associations');

		await Associations.currentlyAssociated.cards.objectAt(0).detachItem();

		assert.equal(Associations.currentlyAssociated.cardCount, 5, '5 Cards Visible');

		let detachModal = document.querySelector('.detach-confirm-modal');
		assert.ok(detachModal, 'Detach Confirmation Model visible');

		await click('.detach-confirm-modal .btn-primary');
		assert.equal(Associations.currentlyAssociated.cardCount, 4, '4 Cards Visible');
	});


	test('Should throw 500 for problem planning fields api', async function (assert) {
		stubCurrentUser(TEST_USER);
		this.server.get('/api/_/problems/:problem_id/planning-fields', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		await renderComponent();
		assert.ok(failureToastrSpy.calledOnce, 'Failure toaster message is shown for planning fields api')
	});

	test('Should throw 500 for problem update api', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };
		
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		this.server.put('/api/_/problems/:problem_id', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		await renderComponent();

		await FormFields.selectSingle('status', 2);
		await PropertyFormConfig.fillCustomText('test text');
		await PropertyFormConfig.fillCustomPara('Some random text in paragraph field');
		await PropertyFormConfig.toggleCustomCheckBox();
		await PropertyFormConfig.fillCustomNumber('1');
		await PropertyFormConfig.update();

		assert.ok(failureToastrSpy.calledOnce, 'Failure toaster message is shown for problem update api')
	});

	/**
	 * BR:
	 * 	- Condition : Status = [Change Requested]
	 *  - Action: Mandate = [problem_cause], Hide = [problem_impact], Disable = [problem_symptom]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Planning Fields: Should manipulate planning fields state', async function (assert) {
		assert.expect(6);

		// Create BR targeting Problem planning fields
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['problem_cause'], property: 'mandate' },
					{ name: ['problem_impact'], property: 'hide' },
					{ name: ['problem_symptom'], property: 'disable' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);
		await renderComponent();

		// Set status to match condition_data to trigger BR
		await FormFields.selectSingle('status', '1'); // Status = Change Requested (matches condition)

		// Assert BR actions are applied
		assert.ok(ProblemDetails.planningFields.cause.isRequired, 'Problem Cause = required via mandate action');
		assert.notOk(ProblemDetails.planningFields.impact.isVisible, 'Problem Impact = hidden via hide action');
		assert.ok(ProblemDetails.planningFields.symptom.isDisabled, 'Problem Symptom = disabled via disable action');

		// Change status back to not match condition and verify reversal
		await FormFields.selectSingle('status', '0'); // Status = Open (doesn't match condition)

		// Assert BR actions are reversed
		assert.notOk(ProblemDetails.planningFields.cause.isRequired, 'Problem Cause = not required');
		assert.ok(ProblemDetails.planningFields.impact.isVisible, 'Problem Impact = visible');
		assert.notOk(ProblemDetails.planningFields.symptom.isDisabled, 'Problem Symptom = enabled');
	});

	/**
	 * BR:
	 * 	- Condition : Status = [Change Requested]
	 *  - Action: Mandate = [problem_cause]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Planning Fields: Should validate mandated fields on form submission', async function (assert) {
		assert.expect(2);

		this.server.get('/api/_/problems/:id/planning-fields', () => ({ problem_planning_fields: [] }));

		// Create validation BR targeting Problem planning fields
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['problem_cause'], property: 'mandate' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);
		await renderComponent();

		// Set status to trigger BR validation
		await FormFields.selectSingle('status', '1'); // Status = Change Requested (matches condition)

		// Try to submit form without filling mandated field
		await PropertyForm.update();

		// Assert validation error is shown
		assert.ok(ProblemDetails.planningFields.cause.isRequired, 'Problem Cause = required');
		assert.ok(ProblemDetails.planningFields.cause.hasError, 'Problem Cause field has validation error');
	});

	/**
	 * BR:
	 * 	- Condition : problem_impact is not empty
	 *  - Action: Hide = [priority]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Planning Fields: Should trigger actions when planning field condition is met', async function (assert) {
		assert.expect(2);

		this.server.get('/api/_/problems/:id/planning-fields', () => ({ problem_planning_fields: [] }));

		// Create BR targeting Problem planning fields with condition on problem_impact
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'problem_impact', operator: 'is_not_empty', evaluate_on: 'current_entity' }]
			},
			action_data: {
				action: [
					{ name: ['priority'], property: 'hide' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);
		await renderComponent();

		// Initially, priority field should be visible
		assert.ok(PropertyForm.isPriorityVisible, 'Priority field is initially visible');

		// Fill problem_impact to trigger the BR condition
		await ProblemDetails.planningFields.impact.openEditor();
		await waitFor('.froala-editor-container .fr-element', { timeout: 2000 });
		await ProblemDetails.planningFields.impact.fillValue('High impact analysis.');
		await ProblemDetails.planningFields.impact.clickSave();
		await settled();

		// Assert that priority field is now hidden due to BR action
		assert.notOk(PropertyForm.isPriorityVisible, 'Priority field is hidden when problem impact is filled');
	});

	/**
	 * BR:
	 * 	- Condition : problem_cause is empty
	 *  - Action: Hide = [priority]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Planning Fields: Should not consider planning fields as empty when they contain image alone (no text)', async function (assert) {
		// Mock planning fields response with field containing only image content but empty description_text
		this.server.get('/api/_/problems/:id/planning-fields', () => ({ problem_planning_fields: [{ id: 1, description: '<div><img src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="></div>', description_text: '', attachments: [], problem_id: 1, name: 'problem_cause' }] }));

		// Create business rule targeting Problem planning fields with condition on problem_cause
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'problem_cause', operator: 'is_empty', evaluate_on: 'current_entity' }]
			},
			action_data: {
				action: [
					{ name: ['priority'], property: 'hide' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);
		await renderComponent();

		assert.ok(PropertyForm.isPriorityVisible, 'Priority field is still visible');
	});

	/**
	 * BR:
	 * 	- Condition : Status = [Change Requested]
	 *  - Action: Mandate = [solution], Mandate = [workaround]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Solution Fields: Should validate mandated fields on form submission', async function (assert) {
		assert.expect(4);

		this.server.get('/api/_/problems/:id/solutions', () => ({ articles: [] }));

		// Create validation BR targeting Problem solution fields
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['solution'], property: 'mandate' },
					{ name: ['workaround'], property: 'mandate' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();

		// Set status to trigger BR validation
		await FormFields.selectSingle('status', '1'); // Status = Change Requested (matches condition)

		// Assert solution fields are now required
		assert.ok(ProblemDetails.solutionFields.permanentSolution.isRequired, 'Permanent Solution = required');
		assert.ok(ProblemDetails.solutionFields.workaround.isRequired, 'Workaround = required');

		// Try to submit form without filling mandated solution fields
		await PropertyForm.update();

		// Assert validation errors are shown for solution fields
		assert.ok(ProblemDetails.solutionFields.permanentSolution.hasError, 'Permanent Solution field has validation error');
		assert.ok(ProblemDetails.solutionFields.workaround.hasError, 'Workaround field has validation error');
	});

	/**
	 * BR:
	 * 	- Condition : Priority = High
	 *  - Action: Hide = [workaround], Disable = [solution]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Solution Fields: Should hide and disable solution fields', async function (assert) {
		assert.expect(4);

		this.server.get('/api/_/problems/:id/solutions', () => ({ articles: [] }));

		// Create BR targeting Problem solution fields
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '3', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['workaround'], property: 'hide' },
					{ name: ['solution'], property: 'disable' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();

		// Initially, both fields should be visible and enabled
		assert.ok(ProblemDetails.solutionFields.workaround.isVisible, 'Workaround field is initially visible');
		assert.notOk(ProblemDetails.solutionFields.permanentSolution.isDisabled, 'Solution field is initially enabled');

		// Set priority to High to trigger BR validation
		await FormFields.selectSingle('priority', '2');

		// Assert fields are hidden/disabled as per BR actions
		assert.notOk(ProblemDetails.solutionFields.workaround.isVisible, 'Workaround field is hidden');
		assert.ok(ProblemDetails.solutionFields.permanentSolution.isDisabled, 'Solution field is disabled');
	});

	/**
	 * BR:
	 * 	- Condition : solution is not empty
	 *  - Action: Hide = [priority]
	 *  - form_type : 'edit_form'
	 */
	test('BR on Problem Solution Fields: Should trigger actions when solution field condition is met', async function (assert) {
		assert.expect(2);

		this.server.get('/api/_/problems/:id/solutions', () => ({ articles: [] }));

		// Create BR targeting Problem solution fields with condition on solution
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'solution', operator: 'is_not_empty', evaluate_on: 'current_entity' }]
			},
			action_data: {
				action: [
					{ name: ['priority'], property: 'hide' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);
		await renderComponent();

		// Initially, priority field should be visible
		assert.ok(PropertyForm.isPriorityVisible, 'Priority field is initially visible');

		// Add a permanent solution to trigger the BR condition
		await ProblemDetails.openPermanentSolutionModal();
		await ProblemDetails.insertSolutionContent();
		await settled();

		// Assert that priority field is now hidden due to BR action
		assert.notOk(PropertyForm.isPriorityVisible, 'Priority field is hidden when solution is added');
	});

	/**
	 * BR:
	 * 	- Condition : Priority = High
	 *  - Action: Hide = [config_item_ids]
	 *  - form_type : 'edit_form'
	 */
	test('Should hide assets tab via business rule', async function (assert) {
		assert.expect(2);

		// Create BR to hide assets tab when priority is High
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '3', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['config_item_ids'], property: 'hide' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		// Initially, assets tab should be visible
		assert.ok(ProblemDetails.isAssetTabVisible, 'Assets tab is initially visible');

		// Set priority to High to trigger BR
		await FormFields.selectSingle('priority', '2');
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		// Assert that assets tab is now hidden due to BR action
		assert.notOk(ProblemDetails.isAssetTabVisible, 'Assets tab is hidden when priority is set to High');
	});

	test('Should display error toaster for system wide enforced BR violation on problem planning field', async function (assert) {
		const BR_VIOLATION_RESPONSE = {
			errors: [
				{
					code: 'violated_business_rules',
					message: 'Business Rules Violated',
					description: {
						field_is_mandatory: 'problem_impact'
					}
				}
			]
		};

		this.server.put('/api/_/problems/:id', () => {
			return new Response(400, {}, BR_VIOLATION_RESPONSE);
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule'] });
		stubCurrentUser(TEST_USER);

		const failureFlash = spyFlashMessage('danger');

		await renderComponent();

		// Make a form change
		await FormFields.selectSingle('status', '1');
		// Trigger update to get BR violation
		await PropertyForm.update();

		// Verify error toaster was shown with exact translated message
		assert.ok(failureFlash.calledOnce, 'Business rule violation error toaster is shown');

		const expectedMessage = this.intl.t('fs.tickets.errors.violated_business_rules') +
			this.intl.t('fs.tickets.errors.business_rules_code.field_is_mandatory', {
				label: this.intl.t('fs.problems.details.analysis.impact')
			});
		assert.equal(failureFlash.getCall(0).args[0], expectedMessage, `Error message is: "${expectedMessage}"`);
	});

	test('Should show Tasks tab via business rule', async function (assert) {
		assert.expect(2);

		// Create BR to show tasks tab when priority is Low
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['tasks'], property: 'show' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule', 'itsm_task_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		assert.ok(ProblemDetails.isTasksTabVisible, 'Tasks tab is initially visible');

		// Set priority to High (value '3') to trigger BR - this should hide the tasks tab
		await FormFields.selectSingle('priority', '3');
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		// Assert that tasks tab is now hidden due to BR 'hide' action
		assert.notOk(ProblemDetails.isTasksTabVisible, 'Tasks tab is hidden when priority is set to High (BR hide action)');
	});

	test('Should enable/disable Add Task CTA via business rule', async function (assert) {
		assert.expect(3);

		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['add_task'], property: 'enable' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule', 'itsm_task_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		assert.ok(ProblemDetails.isTasksTabVisible, 'Tasks tab is initially visible');

		await ProblemDetails.clickTasksTab();


		// Set priority to High (value '3') to trigger BR - this should hide the tasks tab
		await FormFields.selectSingle('priority', '3');
		await settled();

		assert.ok(ProblemDetails.isAddTaskBtnVisisble, 'Add Task button is visible');
		assert.ok(ProblemDetails.isAddTaskDisabled, 'Add Task CTA is disabled');
	});

	test('Should enable/disable Edit Task CTA via business rule', async function (assert) {

		// Load task fields
		this.server.loadFixtures('problemTaskFields');

		const mockTask1 = {
			id: 1,
			problem_id: 1,
			title: 'Test Task',
			status: 1,
			description: 'Test task description',
			user_id: 1,
			stack_rank: 1,
			agent: {
				id: 1,
				name: 'Test Agent'
			}
		};

		const mockTask2 = {
			id: 2,
			problem_id: 1,
			title: 'F2S Dependent Task',
			status: 1,
			description: 'Task with F2S dependency',
			user_id: 1,
			stack_rank: 2,
			agent: {
				id: 1,
				name: 'Test Agent'
			}
		};

		this.server.get('/api/_/problems/:id/tasks', () => {
			return {
				tasks: [mockTask1, mockTask2]
			};
		});

		this.server.get('/api/_/problems/:id/tasks/:task_id', (schema, request) => {
			const taskId = parseInt(request.params.task_id);
			const task = taskId === 1 ? mockTask1 : mockTask2;
			return {
				task: task
			};
		});

		// Create BR: priority = 1 → enable edit_task
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['edit_task'], property: 'enable' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule', 'itsm_task_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		await ProblemDetails.clickTasksTab();
		await settled();

		assert.notOk(ProblemDetails.isEditTaskStatusDisabled, '[Before BR] Edit Task CTA is enabled');
		assert.notOk(ProblemDetails.isF2SDependencyToggleDisabled, '[Before BR] F2S Dependency toggle is enabled');
		assert.notOk(ProblemDetails.stackRankInput.objectAt(0).isDisabled, '[Before BR] Task Stack Rank input is enabled');
		assert.ok(ProblemDetails.isDragHandleVisible, '[Before BR] Task drag handle is visible');
		await ProblemDetails.clickTasksActionsBtn();
		assert.ok(ProblemDetails.isMoveToBottomMenuVisible, '[Before BR] Move to Bottom menu is visible in task actions dropdown');

		// Check disable via BR
		await FormFields.selectSingle('priority', '3');
		await settled();

		assert.ok(ProblemDetails.isEditTaskStatusDisabled, '[After BR1] Edit Task CTA is disabled via BR');
		assert.ok(ProblemDetails.isF2SDependencyToggleDisabled, '[After BR1] F2S Dependency toggle is disabled along with Edit Task CTA');
		assert.ok(ProblemDetails.stackRankInput.objectAt(0).isDisabled, '[After BR1] Task Stack Rank input is disabled');
		assert.notOk(ProblemDetails.isDragHandleVisible, '[After BR1] Task drag handle is hidden along with Edit Task CTA');

		await ProblemDetails.clickTasksActionsBtn();
		assert.notOk(ProblemDetails.isMoveToBottomMenuVisible, '[After BR1] Move to Bottom menu is hidden in task actions dropdown');

		await ProblemDetails.clickTaskShowBtn();

		assert.ok(ProblemDetails.isEditTaskModalDisabled, '[After BR1] Edit Task CTA in Task modal view is disabled via BR');
	});

	test('Should enable/disable delete Task CTA via business rule', async function (assert) {

		// Load task fields
		this.server.loadFixtures('problemTaskFields');

		this.server.get('/api/_/problems/:id/tasks', () => {
			return {
				tasks: [{
					id: 1,
					problem_id: 1,
					title: 'Test Task',
					status: 1,
					description: 'Test task description',
				}]
			};
		});

		// Create BR: priority = 1 → enable edit_task
		this.server.create('business-rule', 'forProblemModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'problem' }]
			},
			action_data: {
				action: [
					{ name: ['delete_task'], property: 'enable' }
				]
			}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_problem_business_rule', 'itsm_task_business_rule'] });
		stubCurrentUser(TEST_USER);

		await renderComponent();
		await settled();

		await ProblemDetails.clickMoreTabsBtn();
		await ProblemDetails.clickTasksTab();
		await settled();

		await ProblemDetails.clickTasksActionsBtn();
		assert.notOk(ProblemDetails.isDeleteTaskButtonDisabled, 'Delete Task CTA is enabled by default');

		await FormFields.selectSingle('priority', '3');
		await settled();

		await ProblemDetails.clickTasksActionsBtn();

		assert.ok(ProblemDetails.isDeleteTaskButtonDisabled, 'Delete Task CTA is disabled via BR');

		// Hover the wrapper (tooltip target); triggerEvent on the disabled button is not allowed
		await triggerEvent('#delete-task-wrapper-1', 'mouseenter');
		await waitFor('.task-btn-disabled-tooltip', { timeout: 1000 });
		assert.ok(ProblemDetails.isDeleteTaskDisabledTooltipVisible, 'Delete task disabled tooltip is visible on hover');
	});
});
