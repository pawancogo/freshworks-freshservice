import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import manageSettingsObj from 'freshservice/tests/pages/admin/assignment-policies/manage-settings';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { selectChoose } from 'ember-power-select/test-support/helpers'

module('Integration | Component | admin/assignment-policies/manage-settings', function(hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		this.server.createList('agent', 1 , { work_schedule_id: 2 } );
		this.server.createList('agent', 3 , { work_schedule_id: 1 } );
		this.setProperties({
			selectedSetting: {
				key: 'work_schedule',
				modal_title: 'fs.assignment_policies.manage_settings.manage_ws',
			},
		});
		this.server.get('/api/_/work-schedules', () => {
			return {
				work_schedules: [
					{ id: 1, name: 'Default Work Schedule' },
					{ id: 2, name: 'Night Shift' }
				]
			};
		});
	});

	test('Should send the correct query params to the API', async function(assert) {
		assert.expect(8);
		const searchTerm = 'test';
		const filterHash = JSON.stringify([
			{
				value: [1],
				condition: "agent_group_id",
				operator: "is_in",
			}
		])

		this.server.get('/api/_/agents', (schema, request) => {
			const queryParams = request.queryParams;
			const actualFilterHash = queryParams.query ? filterHash : undefined;
			const actualSearchTerm = queryParams.search_term ? searchTerm : undefined;
			assert.equal(queryParams.query, actualFilterHash, 'Query params are sent correctly');
			assert.equal(queryParams.search_term, actualSearchTerm, 'Search term is sent correctly');
			return { agents: schema.db.agents, meta: { total_count: schema.db.agents.length } };
		});

		this.server.get('/api/_/search/autocomplete/agent_groups', () => {
			return {
				results: [
					{ id: 1, value: 'Test Group' }
				]
			}
		})

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);
		await manageSettingsObj.searchInput(searchTerm);
		await manageSettingsObj.triggerKeyUpOnSearchField({ which: 13 });
		await settled();

		await manageSettingsObj.clickFilterButton();
		await manageSettingsObj.groupDropdownTrigger();
		await manageSettingsObj.groupDropdownInput('Test Group');
		await selectChoose('[formserv-field-name="agent_group_id"]', 'Test Group');
		await manageSettingsObj.clickApplyFilters();
		// remove filter
		await manageSettingsObj.clickResetFilters();
	});

	test('Should naviagate to next page on click of pagination btn', async function(assert) {
		const agentName =  this.server.schema.db.agents[2].first_name + ' ' + this.server.schema.db.agents[2].last_name;
		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@perPage={{2}}
				@module="ticket"
			/>
		`);
		assert.strictEqual(manageSettingsObj.agentsList.length, 2, 'First page shows 2 agents');
		await manageSettingsObj.clickPaginationNext();
		assert.strictEqual(manageSettingsObj.agentsList[0].name, agentName , 'Agent name from second page');
	});

	test('Should bulk update agents', async function(assert) {
		const successFlash = spyFlashMessage("success");
		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		await manageSettingsObj.clickSelectAll();
		await manageSettingsObj.triggerBulkUpdate();
		await manageSettingsObj.clickFirstWs();
		assert.true(successFlash.calledOnce, 'Success message was shown');
	});

	test('Should show error message on bulk update failure', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.put('/api/_/agents/bulk-update', {}, 500);

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		await manageSettingsObj.clickSelectAll();
		await manageSettingsObj.triggerBulkUpdate();
		await manageSettingsObj.clickFirstWs();
		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Should show error message when agents fetch fails', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.get('/api/_/agents', {}, 500);

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Should show error message when work schedules fetch fails', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.get('/api/_/work-schedules', {}, 500);

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Should update the work schedule for an agent', async function(assert) {
		const successFlash = spyFlashMessage("success");
		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);
		await manageSettingsObj.triggerWsDropdown();
		await manageSettingsObj.selectFirstWs();
		assert.true(successFlash.calledOnce, 'Success message was shown');
	});

	test('Should show error message when updating work schedule fails', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.put('/api/_/agents/bulk-update', {}, 500);

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		await manageSettingsObj.triggerWsDropdown();
		await manageSettingsObj.selectFirstWs();

		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Should update the load limit for an agent', async function(assert) {
		const successFlash = spyFlashMessage("success");
		this.setProperties({
			selectedSetting: {
				key: 'load',
				modal_title: 'fs.assignment_policies.manage_settings.manage_load',
			}
		});
		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		await manageSettingsObj.fillLoadInput('100');

		await manageSettingsObj.cancelLoad();

		await manageSettingsObj.fillLoadInput('300');
		await manageSettingsObj.saveLoad();
		assert.true(successFlash.calledOnce, 'Success message was shown');
	});

	test('Should show error message when updating load limit fails', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.put('/api/_/agents/bulk-update', {}, 500);

		this.setProperties({
			selectedSetting: {
				key: 'load',
				modal_title: 'fs.assignment_policies.manage_settings.manage_load',
			}
		});

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		await manageSettingsObj.fillLoadInput('100');
		await manageSettingsObj.saveLoad();

		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Should bulk update load limit for agents', async function(assert) {
		const successFlash = spyFlashMessage("success");
		this.setProperties({
			selectedSetting: {
				key: 'load',
				modal_title: 'fs.assignment_policies.manage_settings.manage_load',
			}
		});

		await render(hbs`
			<Admin::AssignmentPolicies::ManageSettings
				@selectedSetting={{this.selectedSetting}}
				@toggleModal={{true}}
				@module="ticket"
			/>
		`);

		await manageSettingsObj.clickSelectAll();
		await manageSettingsObj.triggerBulkUpdate();

		await manageSettingsObj.fillBulkLoadInput('100');
		await manageSettingsObj.cancelBulkLoad();

		await manageSettingsObj.triggerBulkUpdate();
		await manageSettingsObj.fillBulkLoadInput('300');
		await manageSettingsObj.saveBulkLoad();

		assert.true(successFlash.calledOnce, 'Success message was shown');
	});
});
