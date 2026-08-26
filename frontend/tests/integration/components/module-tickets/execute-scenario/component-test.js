import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import ENV from 'freshservice/config/environment';
import tickets from 'freshservice/mirage/fixtures/tickets';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import scenarioObject from 'freshservice/tests/pages/components/module-tickets/execute-scenario';

const defaultTestUser = {
	userData: {
		privileged_workspaces: {
			manage_tickets: [8],
			manage_scenario_automation_rules: [101, 102, 103],
		},
	},
};

const globalTicketTestUser = {
	userData: {
		privileged_workspaces: {
			manage_tickets: [1],
			manage_scenario_automation_rules: [101, 102, 103],
		},
	},
};
const testAccount = {
	isMultiWorkspaceMode: true,
	hasTempFeature() {
		return true;
	},
};

const errorResponse = {
	access_denied: { errors: [{ code: 'access_denied' }] },
	violated_business_rules: {
		errors: [
			{
				code: 'violated_business_rules',
				description: { custom_validation: 'business rules violated' },
			},
		],
	},
};

module('Integration | Component | module-tickets/execute-scenario', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser(defaultTestUser);
			stubCurrentAccount({
				isMultiWorkspaceMode: false
			});
			this.store = this.owner.lookup('service:store');
			this.server.loadFixtures('scenario_automations');
			this.sinon = getSinonContext();
		});

		test('Should render execute-scenario Component', async function (assert) {
			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} />`
			);

			assert.ok(scenarioObject.isExecuteScenarioModalVisible);
			assert.equal(scenarioObject.scenarioCount, 20, '20 Scenarios are fetched');
		});

		test('Generating new scenario URL with esm_enhancements temp feature', async function (assert) {
			stubCurrentUser(defaultTestUser);
			stubCurrentAccount(testAccount);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} @workspaceId={{11}} />`
			);

			assert.equal(
				scenarioObject.newScenarioBtnLinkTo,
				`${window.location.origin}${ENV.workspacePath}2/admin/scenario_automations/new`
			);
		});

		test('Should show all the scenarios when GLOBAL_WORKSPACE_DISPLAY_ID is present in manageTicketWorkspaces', async function (assert) {
			stubCurrentUser(globalTicketTestUser);
			stubCurrentAccount(testAccount);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} @workspaceId={{1}} />`
			);

			assert.equal(scenarioObject.scenarioCount, 20);
		});

		test('Should show workspace specific scenarios', async function (assert) {
			stubCurrentUser(defaultTestUser);
			stubCurrentAccount(testAccount);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} @workspaceId={{11}} />`
			);

			assert.equal(scenarioObject.scenarioCount, 2);
		});

		test('Should show scenarios based on user access', async function (assert) {
			stubCurrentUser(defaultTestUser);
			stubCurrentAccount(testAccount);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} @workspaceId={{1}} />`
			);

			assert.equal(scenarioObject.scenarioCount, 1);
		});

		test('Search in execute-scenario Component and visibility check of that scenario', async function (assert) {
			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} />`
			);

			assert.equal(
				scenarioObject.scenarioCount,
				20,
				'All scenarios are rendered'
			);

			await scenarioObject.fillSearchScenario('scenario 1');

			assert.equal(
				scenarioObject.fetchedScenarios.objectAt(0).title,
				'scenario 1',
				'Search works in Execute-Scenario'
			);

			assert.equal(
				scenarioObject.visibilityText,
				`Finance Admin / ${this.intl.t('fs.tickets.bulk_actions.shared')}`
			); //display 'Finance Admin' as workspace name if workspace id is present in the scenario(scenario 1) and 'Shared' as visibility

			await scenarioObject.fillSearchScenario('scenario 2');

			assert.equal(
				scenarioObject.fetchedScenarios.objectAt(0).title,
				'scenario 2',
				'Search works in Execute-Scenario'
			);

			assert.equal(
				scenarioObject.visibilityText,
				this.intl.t('fs.tickets.bulk_actions.personal')
			); //display 'Personal' as visibility and not displaying the workspace name as workspace id is not presenting in the 'scenario 2'

			// checking the non existing scenario
			await scenarioObject.fillSearchScenario('scenario 25');

			assert.equal(scenarioObject.scenarioCount, 0);
		});

		test('Execute the first scenario', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			this.setProperties({
				selectedRows: tickets[0],
				openExecuteScenarioModal: true,
			});

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{this.openExecuteScenarioModal}} @selectedEntities={{this.selectedRows}} @completionCallback={{fn (mut this.openExecuteScenarioModal) false }} />`
			);

			assert.ok(scenarioObject.isExecutebtnVisible);

			await scenarioObject.clickExecuteButton();

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.tickets.bulk_actions.success_message', {
						rule_name: 'scenario 1',
						count: 1,
					})
				),
				'Success toaster message is displayed on successful update'
			); //Scenario scenario 1 will be executed on 1 ticket(s)

			assert.equal(scenarioObject.isExecuteScenarioModalVisible, false);
		});

		test('Render the execute scenario with "isShowPage" prop', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			this.setProperties({
				selectedRows: tickets,
				openExecuteScenarioModal: true,
			});

			await render(
				hbs`<ModuleTickets::ExecuteScenario @isShowPage={{true}} @toggleModal={{this.openExecuteScenarioModal}} @selectedEntities={{this.selectedRows}} @completionCallback={{fn (mut this.openExecuteScenarioModal) false }} />`
			);

			await scenarioObject.clickExecuteButton();

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t(
						'fs.tickets.details.quick_actions.exec_scenario_success_message',
						{
							rule_name: 'scenario 1',
						}
					)
				),
				'Success toaster message is displayed on successful update'
			); // Executed the scenario scenario 1

			assert.equal(scenarioObject.isExecuteScenarioModalVisible, false);
		});

		test('Should throw something went wrong toaster on error while fetching the scenarios', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');

			this.server.get('api/_/scenario_automations', null, 500);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} />`
			);

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')) // Something went wrong. Please try again later.
			);
		});

		test('Should throw 403-AccessDenied error toaster when trying to execute a scenario', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');

			this.setProperties({
				selectedRows: tickets[0],
				openExecuteScenarioModal: true,
			});

			this.server.put('api/_/tickets/execute_scenario', errorResponse.access_denied, 403);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{this.openExecuteScenarioModal}} @selectedEntities={{this.selectedRows}} @completionCallback={{fn (mut this.openExecuteScenarioModal) false }} />`
			);

			await scenarioObject.clickExecuteButton();

			assert.ok(dangerFlash.calledWith('fs.tickets.errors.invalid_privilege')); // Not authorized to perform this operation
		});

		test('Should throw 403-BR violated error toaster when trying to execute a scenario', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');

			this.setProperties({
				selectedRows: tickets[0],
				openExecuteScenarioModal: true,
			});

			this.server.put(
				'api/_/tickets/execute_scenario',
				errorResponse.violated_business_rules,
				403
			);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{this.openExecuteScenarioModal}} @selectedEntities={{this.selectedRows}} @completionCallback={{fn (mut this.openExecuteScenarioModal) false }} />`
			);

			await scenarioObject.clickExecuteButton();

			assert.ok(dangerFlash.calledWith('business rules violated'));
		});

		test('Should throw 500-SomethingWentWrong error toaster when trying to execute a scenario', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');

			this.setProperties({
				selectedRows: tickets[0],
				openExecuteScenarioModal: true,
			});

			this.server.put('api/_/tickets/execute_scenario', null, 500);

			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}}  @selectedEntities={{this.selectedRows}} />`
			);

			await scenarioObject.clickExecuteButton();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')) // Something went wrong. Please try again later.
			);
		});

		test('MSP_ENV: Should render execute-scenario Component', async function (assert) {
			const querySpy = this.sinon.spy(this.store, 'query');
			await render(
				hbs`<ModuleTickets::ExecuteScenario @toggleModal={{true}} @workspaceId={{11}} />`
			);

			assert.ok(scenarioObject.isExecuteScenarioModalVisible);
			assert.equal(scenarioObject.scenarioCount, 20, '20 Scenarios are fetched');
			assert.ok(querySpy.calledWith('scenario-automation', {workspace_id: 11}), 'Query is called with workspace_id');
		});
	}
);
