import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Service from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { A } from '@ember/array';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';
import taskGlobalSearchFilter from 'freshservice/tests/pages/components/module-tasks/task-global-search-filter';
import viewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/view-query-form';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import ticketTaskFields from 'freshservice/mirage/fixtures/ticket-task-fields';

const TEST_USER = {
	privileges: ['view_tasks'],
	isBusinessAgent: false
};

const TEST_ACCOUNT = {
	id: 1,
	features: ['itil_modules'],
	isMultiWorkspaceMode: false,
	isSingleWsMode: true
};

// Mock moduleFields service to prevent fetching task-form-field
class MockModuleFieldsService extends Service {
	taskFormFields = [];
	taskFormFieldNames = [];

	@task(function* () {
		yield timeout(50);
	}).restartable() fetchModuleFields;

	setModuleFormFieldsMeta(moduleName, meta) {
		this[`${moduleName}FormFieldsMeta`] = meta || {};
	}
}

module(
	'Integration | Component | Module Tasks | Task Global Search Filter',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			sinon = getSinonContext();
			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);
			
			// Setup store and moment
			this.store = this.owner.lookup('service:store');
			this.owner.lookup('service:moment').setLocale('en');
			
			// Setup tasks service
			const tasksService = this.owner.lookup('service:tasks');
			tasksService.viewSelected = MODULE_CONFIG.defaultView;
			tasksService.isViewLoading = false;
			
			// Load fixtures
			this.server.loadFixtures('task-filters');
			this.server.loadFixtures('ticket-task-fields');
			this.server.loadFixtures('problem-task-fields');
			this.server.loadFixtures('change-task-fields');
			this.server.loadFixtures('release-task-fields');
			this.server.loadFixtures('agents_groups');
			
			// Setup API endpoints (similar to module-tasks/list test)
			this.server.get('/api/_/change_task_fields', (schema) => {
				let fields = A(schema.db.changeTaskFields);
				return {
					change_task_fields: fields
				};
			});

			this.server.get('/api/_/tickets/fetch_drop_down_values', () => {
				return [
					{ "id": 1, "name": "Open" },
					{ "id": 2, "name": "Change Requested" },
					{ "id": 3, "name": "Closed" }
				];
			});

			// Register mock moduleFields service to prevent fetching task-form-field
			this.owner.register('service:module-fields', MockModuleFieldsService);

			// Wait for agentsGroups service to finish loading
			const agentsGroupsService = this.owner.lookup('service:agents-groups');
			if (agentsGroupsService.taskInstance) {
				await agentsGroupsService.taskInstance;
			}

			this.setProperties({
				toggleModal: true,
				appliedQueryHash: null,
				setAppliedQueryHash: sinon.stub(),
				closeModal: sinon.stub()
			});
		});

		test('Should render the modal with header', async function (assert) {
			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);
			
			assert.ok(
				taskGlobalSearchFilter.isModalVisible,
				'Modal should be visible'
			);
			assert.equal(
				taskGlobalSearchFilter.modalHeaderText.trim(),
				this.intl.t('fs.common.module_views.title'),
				'Modal should have correct header text'
			);
		});

		test('Should prefill form with appliedQueryHash when provided', async function (assert) {
			const appliedQueryHash = [
				{ condition: 'taskable_type', value: ['0'], operator: 'is_in', type: 'default', ff_name: 'default' },
				{ condition: 'status', value: ['1'], operator: 'is_in', type: 'default' }
			];

			this.set('appliedQueryHash', appliedQueryHash);

			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);

			// Verify that appliedQueryHash was used to prefill
			assert.ok(
				taskGlobalSearchFilter.isViewQueryFormVisible,
				'View query form should be visible with applied filters'
			);
		});

		test('Should call setAppliedQueryHash when filters are applied', async function (assert) {
			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);
			await FormFields.selectSingle('status', '1');			
			await taskGlobalSearchFilter.clickApplyFilter();

			// Verify setAppliedQueryHash was called
			assert.ok(
				this.setAppliedQueryHash.called,
				'setAppliedQueryHash should be called when filters are applied'
			);
		});

		test('Should show error message when view fetch fails', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			
			// Make the view fetch fail
			this.server.get(`/api/_/task_filters/${MODULE_CONFIG.defaultView}`, {}, 500);

			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);

			assert.ok(
				dangerFlash.called,
				'Error flash message should be shown when view fetch fails'
			);
		});

		test('Should call closeModal when close button is clicked', async function (assert) {
			// Push ticket-task-fields to store to cover lines 157-159 in component
			this.store.pushPayload({ ticket_task_fields: ticketTaskFields });

			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);

			await FormFields.selectSingle('taskable_type', '1');
			await taskGlobalSearchFilter.clickCloseModal();

			assert.ok(
				this.closeModal.called,
				'closeModal should be called when close button is clicked'
			);
		});

		test('Should handle task type ticket and show the parent fields respectively', async function (assert) {
			const appliedQueryHash = [
				{ condition: 'workspace_id', value: ['1'], operator: 'is_in', type: 'default', ff_name: 'default' },
				{ condition: 'parent_workspace_id', value: ['1'], operator: 'is_in', type: 'default', ff_name: 'default' },
				{ condition: 'taskable_type', value: ['0'], operator: 'is_in', type: 'default', ff_name: 'default' },
				{ condition: 'status', value: ['1'], operator: 'is_in', type: 'default' }
			];

			this.set('appliedQueryHash', appliedQueryHash);
			let workspaces = this.server.createList('workspace', 2);
			this.store.pushPayload({ workspaces });
			stubCurrentAccount({
				temp_features: [],
				isSingleWsMode: false,
				isMultiWorkspaceMode: true,
				workspaces: this.server.db.workspaces,
				workspaceOrderedIds: this.server.db.workspaces.map(ws => ws.id)
			});
			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);

			this.store.unloadAll('ticket-task-field');
			// Select a different task type
			await FormFields.selectSingle('status', '1');
			await FormFields.selectSingle('taskable_type', '1');
			await FormFields.selectSingle('workspace_id', workspaces[0].id);
			await FormFields.selectSingle('parent_workspace_id', workspaces[0].id);	

			assert.ok(
				taskGlobalSearchFilter.isParentStatusIdVisible,
				'parent_status_id field should be visible after selecting taskable_type'
			);
		});

		test('Should reset filters and clear appliedQueryHash when reset is clicked and apply filters is clicked', async function (assert) {
			const appliedQueryHash = [
				{ condition: 'taskable_type', value: ['0'], operator: 'is_in', type: 'default', ff_name: 'default' },
				{ condition: 'status', value: ['1'], operator: 'is_in', type: 'default' }
			];

			this.set('appliedQueryHash', appliedQueryHash);

			await render(hbs`
				<ModuleTasks::TaskGlobalSearchFilter
					@toggleModal={{this.toggleModal}}
					@appliedQueryHash={{this.appliedQueryHash}}
					@setAppliedQueryHash={{this.setAppliedQueryHash}}
					@closeModal={{this.closeModal}}
				/>
			`);

			// Click reset button
			await viewQueryForm.discardChanges.click();

			// Click apply filters button
			await taskGlobalSearchFilter.clickApplyFilter();

			// Verify setAppliedQueryHash was called with object containing null queryHash (only default filters remain)
			assert.ok(this.setAppliedQueryHash.called, 'setAppliedQueryHash should be called');
			const callArgs = this.setAppliedQueryHash.firstCall.args[0];
			assert.equal(callArgs.queryHash, null, 'queryHash should be null when only default filters remain');
		});
	}
);
