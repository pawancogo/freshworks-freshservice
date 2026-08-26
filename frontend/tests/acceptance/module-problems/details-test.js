import sinon from 'sinon';
import Response from "ember-cli-mirage/response";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

import { module, skip, test } from 'qunit';
import { triggerKeyDown } from 'ember-keyboard';
import { tick } from 'freshservice/tests/lib/utils';
import { currentURL, visit, click, currentRouteName, settled, waitFor, waitUntil } from '@ember/test-helpers';

// setups
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";

// pages
import NotePage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/notes';
import TaskPage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/tasks';
import QuickActions from 'freshservice/tests/pages/components/module-problems/details/quick-actions';
import PropertyForm from 'freshservice/tests/pages/components/module-problems/details/property-form';
import PlanningFields from 'freshservice/tests/pages/components/app-components/tcpr-common/planning-fields';

const TEST_ACCOUNT =  {
	features: ['itil_modules'],
	subscription: { subscription_plan: 'Enterprise' }
};

const USER_PRIVILEGES = ['create_problems', 'edit_problems', 'delete_problems', 'view_problems', 'view_solutions', 'publish_solution', 'view_time_entries', 'manage_problem_tasks'];

const TEST_USER = {
	preferences: { shortcuts_enabled: true },
	scopes: ['all_problems'],
	scoped_privileges: { 0: USER_PRIVILEGES, 1: [], 2:[], 3: [] },
	privileges: USER_PRIVILEGES,
	language: 'en',
};

const CLOSURE_RULE_FAILURE_RESP = {
	errors: [
		{
			code: "violated_closure_rules",
			description: {
				"check_problem_time_tracker": "A time entry should be added",
				"check_problem_incompleted_tasks": "All associated tasks should be completed",
				"check_analysis_completed": "Analysis section (includes Root Cause, Impact and Symptom) should be filled",
				"check_workaround_or_solution_added": "Workaround / Solution should be added",
				"invalid_closure_rule": "Invalid closure rule"
			},
			message: "Closure rules violated"
		}
	]
}

module('Acceptance | module-problems/details', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			dashboard: {
				sample_dashboard: {
					preview_msg: "This dashboard is built on sample data. Checkout <button id=\"preview_dashboard_video\" class=\"btn-link\">how it works</button> or <button id=\"dismiss_sample_db_banner\" class=\"btn-link\">dismiss</button> to view real data"
				}
			}
		}
	});

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('problems');
		this.problemId = 2;

		this.deletedProblem = this.server.create('problem', {id: 5}, 'withRequester','asDeleted');
		this.server.loadFixtures('dashboards');
	});

	hooks.afterEach(function() {
		this.owner.destroy('service:store');
	});

	hooks.after(function () {
		this.server?.shutdown();
	});

	test('should show proper error message when the server throws 5XX', async function(assert) {
		this.server.get('/api/_/problems/:id', {}, 500);

		const problemShowRoute = this.owner.lookup('route:problems/show');
		const dangerFlash = spyFlashMessage("danger");
		// const EXPECTED_TOASTER_MSG = this.intl.t('fs.errors.not_allowed');

		await problemShowRoute.model({ problem_id: 4 }, { abort: () => {} });

		assert.ok(dangerFlash.calledOnce, 'Error flash is shown when the server throws 5XX');
	});

	test('should show proper error message when the user does not have required privileges', async function(assert) {
		this.server.get('/api/_/problems/:id', {}, 403);

		const problemShowRoute = this.owner.lookup('route:problems/show');
		const dangerFlash = spyFlashMessage("danger");
		// const EXPECTED_TOASTER_MSG = this.intl.t('fs.errors.not_allowed');

		await problemShowRoute.model({ problem_id: 4 }, { abort: () => {} });

		assert.ok(dangerFlash.calledOnce, 'Error flash is shown when the user does not have required privileges');
	});

	test('Should open new note modal via shortcut', async function(assert) {
		await visit('/problems/1');
		await triggerKeyDown('n');
		await waitFor('.note-form-modal');
		
		assert.ok(NotePage.modalExists);
	});

	test('Should open new task modal via shortcut', async function(assert) {
		await visit('/problems/1');
		await triggerKeyDown('t');
		await waitFor('.task-modal');
		assert.ok(TaskPage.modalExists);
	});

	test('after problem deletion, should redirect to dashboard, and should be able to undo deletion from toaster', async function(assert) {
		await visit('/problems/1');
		this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();

		await QuickActions.quickActions.clickMoreBtn();
		await QuickActions.quickActions.clickDeleteBtn();
		await click('[data-test-id="modal-submit"]');

		await settled();

		assert.equal(currentRouteName(), 'problems.view.show');

		this.sinon.stub(this.router, 'transitionTo');
		await click('[class="flash-undo-action"] button');

		await settled();

		await waitUntil(() => this.router.transitionTo.calledOnce, {timeout: 2000})
		assert.ok(this.router.transitionTo.calledOnce);

	});

	test('should redirect to details tab and open respective planning field editor on quick update', async function(assert) {
		await visit(`/problems/${this.problemId}`);
		await settled();

		const causePlanningEditorSelector = `[data-test-id='planning-field-problem_cause'] ${PlanningFields.SELECTORS.PLANNING_EDITOR.DESC_FIELD}`;
		const impactPlanningEditorSelector = `[data-test-id='planning-field-problem_impact'] ${PlanningFields.SELECTORS.PLANNING_EDITOR.DESC_FIELD}`;

		await QuickActions.quickActions.clickUpdateBtn();
		await QuickActions.quickActions.clickProblemCauseUpdate();
		await waitFor(causePlanningEditorSelector, { timeout: 1000 });
		
		await tick(500);
		
		const froalaElement = document.querySelector(causePlanningEditorSelector);
		assert.equal(document.activeElement, froalaElement, 'Problem cause is scrolled into view and focussed on click of quick update problem cause');

		await click('[data-test-multitab-navitem][data-test-id="notes"]');
		
		assert.true(currentURL().endsWith('notes'), 'Current tab is at notes');
		
		await QuickActions.quickActions.clickUpdateBtn();
		await QuickActions.quickActions.clickProblemImpactUpdate();
		await waitFor(impactPlanningEditorSelector, { timeout: 1000 });

		await tick(500);

		const newFroalaElement = document.querySelector(impactPlanningEditorSelector);
		assert.equal(document.activeElement, newFroalaElement, 'Problem impact is scrolled into view and focussed on click of quick update problem impact');
		assert.true(currentURL().endsWith('details'), 'Current tab is switched to details');		
	});
	
	test('should test edit and disabled edit quick solution update action', async function(assert) {
		this.server.get('/api/_/problems/:id/solutions', () => { 
			return { articles: [] };
		});

		await visit(`/problems/${this.problemId}`);
		await settled();

		await click('[data-test-multitab-navitem][data-test-id="notes"]');
		
		assert.true(currentURL().endsWith('notes'), 'Current tab is at notes');

		await QuickActions.quickActions.clickUpdateBtn();
		await QuickActions.quickActions.clickWorkaroundBtn();

		await tick();
		
		assert.true(currentURL().endsWith('details'), 'Current tab is switched to details');
		await assert.dom('[data-test-id="insert-solution-modal"]').exists('Insert solution modal open');
	});

	test('should show proper error message when closing problem, which has closure rules requirements that are not met', async function(assert) {
		let dangerFlash = spyFlashMessage("danger");
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTimeTrackingFeature: true,
		});

		this.server.put('/api/_/problems/:id', () => {
			return new Response(400, {}, CLOSURE_RULE_FAILURE_RESP);
		});

		await visit(`/problems/${this.problemId}`);
		await settled();

		assert.notOk(PropertyForm.errorFieldCount, 'All Mandate fields are filled');

		await QuickActions.quickActions.clickMoreBtn();
		await QuickActions.quickActions.clickCloseBtn();
		await settled();

		assert.ok(dangerFlash.calledOnce, 'Unable to close problem because closure rules requirements not met');

		// show the closure rules errors in flash message
		await click('.view-more-toggle');
		await settled();

		let closureRuleLinkElements = document.querySelectorAll("ul.list li button");

		for (let index = 0; index < closureRuleLinkElements.length; index++) {
			let scrollIntoViewMock = sinon.spy();
			Element.prototype.scrollIntoView = scrollIntoViewMock;
			await click(closureRuleLinkElements[index]);
			await tick(500);

			switch (index) {
				case 0:
					// Time entry rule not met
					assert.ok(scrollIntoViewMock.calledOnce, 'Correctly scrolled to time entries widget [closure-rule = check_problem_time_tracker]');
					break;
				case 1:
					// Incomplete tasks rule not met
					assert.true(currentURL().endsWith('tasks'), 'Switched to tasks tab [closure-rule = check_problem_incompleted_tasks]');
					break;
				case 2:
					// Planning fields rule not met
					assert.true(currentURL().endsWith('details'), 'Switched to details tab [closure-rule = check_analysis_completed]');
					assert.ok(scrollIntoViewMock.calledOnce, 'Correctly scrolled to planning fields [closure-rule = check_analysis_completed]');
					break;
				case 3:
					// Solution workaround rule not met
					assert.true(currentURL().endsWith('details'), 'Switched to details tab [closure-rule = check_workaround_or_solution_added]');
					assert.ok(scrollIntoViewMock.calledOnce, 'Correctly scrolled to solution workaround fields [closure-rule = check_workaround_or_solution_added]');
					break;
				default:
					// Invalid closure rules
					assert.notOk(scrollIntoViewMock.calledOnce, 'nothing happens on invalid closure rule click [closure-rule = invalid_closure_rule]');
			}
		}
	});
});
