import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';
import { set } from '@ember/object';
import Service from '@ember/service';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { module, test } from 'qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';
import { fillIn, render, waitFor, triggerEvent } from '@ember/test-helpers';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import ManageAssignmentSlider from 'freshservice/tests/pages/components/module-workloads/sliders';

class MockWorkloadService extends Service {
	allowedEntities = A(['task', 'ticket', 'change', 'problem', 'release']);

	getAllowedEntityTypes() {
		return this.allowedEntities.map((entity, index) => {
			return {
				id: index,
				label: entity,
				value: entity,
				hasAccess: true
			};
		});
	}
}

module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment/task-form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		set(this, 'store', this.owner.lookup('service:store'));
		this.owner.register('service:workload', MockWorkloadService);

		this.store.pushPayload({
			agents: [{ id: 41, timeZone: 'chennai' }]
		});

		this.server.loadFixtures('tickets');
		this.server.loadFixtures('tasks');
		this.server.loadFixtures('ticketTaskFields');
		this.server.loadFixtures('ticketFormFields');

		await this.store.findAll('task');
		await this.store.findAll('ticket-task-field');
		await this.store.findAll('ticket-form-field');

		this.server.create('workspace', { id: 2 });
		this.store.pushPayload({ workspaces: this.server.db.workspaces });
	});

	test('it renders task form', async function (assert) {
		this.store.pushPayload({
			'ticketFormFields': [{
				id: 'workspace_id',
				name: 'workspace_id',
				label: 'Workspace',
				choices: [{ id: 1, name: 'Default Workspace' }]
			}]
		});

		this.set('assignment', { entityName: 'task' });
		this.set('modelSchema', {
			agentId: '41',
			humanDisplayId: 'TSK-8',
			id: 8,
			get:()=>{},
			taskableType: 'tickets',
			taskableDisplayId: '12',
			description: "Task form",
			planned_effort: {
				'choices': []
			}
		});
		this.set('onUpdate', () => {
		});
		this.set('isDisabled', () => { });
		this.set('applyBusinessRules', () => { });
		this.set('brFormFields', []);
		this.set('agentOptions', []);
		await render(hbs`
      <ModuleWorkloads::ManageAssignmentSlider::EditAssignment::TaskForm @assignment={{this.assignment}} @onUpdate={{this.onUpdate}}
			@agentKey="agentId"
        @modelSchema={{this.modelSchema}} @isDisabled={{this.isDisabled}} @brFormFields={{this.brFormFields}}
        @agentOptions={{this.agentOptions}} @applyBusinessRules={{this.applyBusinessRules}}>
      </ModuleWorkloads::ManageAssignmentSlider::EditAssignment::TaskForm>
    `);
		let editForDisplayId = this.element.querySelector('[data-test-id="wlm-edit-heading"]');
		assert.equal(editForDisplayId.innerText, '#TSK-8', 'Display Id matches');
		await waitFor('.fr-element.fr-view', { timeout: 1000 });
		await fillIn('.fr-element.fr-view', 'updated description');
		assert.equal(this.element.querySelector('.fr-element.fr-view').innerText, 'updated description', 'Description updated');
	});

	test('it applies business rules for task', async function (assert) {
		stubCurrentAccount({ features: ['business_rules'], temp_features: ['itsm_task_business_rule'], isMultiWorkspaceMode: true });

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', {
			workspace_id: 2,
			condition_data: { all: [] },
			action_data: {
				action: [
					{ name: ['owner_id'], property: 'disable' },
					{ name: ['status'], property: 'hide' },
					{ name: ['group_id'], property: 'hide' }
				]
			}
		});

		this.set('closeSlider', () => { });
		this.set('updateModelSchema', () => { });
		this.set('assignmentToBeEdited', {
			entityName: 'task',
			humanDisplayId: 'TSK-220',
			id: 220,
			displayId: 220,
			isEditable: true,
			workspaceId: 2
		});

		await render(hbs`
			<UiComponents::UiModal @toggleModal={{true}} @defaultModal={{false}}
				@modalClassBindings="manage-assignment-slider"
				@closeOnOutsideClick={{false}} @sideModalDirection="right" @closeAction={{this.closeSlider}} as |modal|>
				<ModuleWorkloads::ManageAssignmentSlider::EditAssignment
					@updateModelSchema={{this.updateModelSchema}}
					@refreshMatrixData={{this.closeSlider}}
					@modalSlider={{modal}}
					@showBackLink={{true}}
					@assignment={{this.assignmentToBeEdited}}
					@cancelEditAssignment={{this.closeSlider}}
				/>
			</UiComponents::UiModal>
		`);

		assert.notOk(ManageAssignmentSlider.editForm.status.isPresent, 'Status field should be hidden by BR for task');
		assert.notOk(ManageAssignmentSlider.editForm.group.isPresent, 'Group field should be hidden by BR for task');
		assert.strictEqual(ManageAssignmentSlider.editForm.agent.isDisabled, 'true', 'Agent field should be disabled by BR for task');
	});

	test('it blocks submission when BR mandates description and description is empty', async function (assert) {
		stubCurrentAccount({ features: ['business_rules'], temp_features: ['itsm_task_business_rule'] });
		stubCurrentUser({ privileges: ['manage_tickets'] });

		// eslint-disable-next-line ember/no-private-routing-service
		let router = this.owner.lookup('router:main');
		router.currentRoute = { queryParams: { entity_filters: 'task' } };

		this.server.get('/api/_/tickets/:id/tasks/:task_id', (schema, request) => {
			return schema.tasks.find(request.params.task_id);
		});

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', {
			workspace_id: 2,
			condition_data: { all: [] },
			action_data: { action: [{ name: ['description'], property: 'mandate' }] }
		});

		this.owner.unregister('service:workload');
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task']);
		set(this, 'refreshMatrixData', () => { });

		let [task1] = this.server.createList('task', 1, 'withTicketDisplayId', 'withAgent', 'withTicketTaskableType');
		const dangerSpy = spyFlashMessage('danger');

		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} @refreshMatrixData={{this.refreshMatrixData}} />`);

		await triggerEvent(this.element.querySelector(`[data-test-id="wlm-manage-assignment-card-display-id-${task1.id}"]`), 'mouseenter');
		await ManageAssignmentSlider.editAssignmentTrigger();
		await ManageAssignmentSlider.editForm.title.fillIn('Updated title');
		await ManageAssignmentSlider.saveEditForm();

		assert.ok(dangerSpy.called, 'Should show validation error when BR-mandated description is empty');

		await waitFor('.fr-element.fr-view', { timeout: 1000 });
		await fillIn('.fr-element.fr-view', 'Task description added');

		const successSpy = spyFlashMessage('success');
		await ManageAssignmentSlider.saveEditForm();

		assert.ok(successSpy.called, 'Should save successfully when BR-mandated description is filled');
	});

	test('BR on workload task save: Should show error when backend returns violated_business_rules', async function (assert) {
		stubCurrentAccount({ features: ['business_rules'], temp_features: ['itsm_task_business_rule'] });
		stubCurrentUser({ privileges: ['manage_tickets'] });

		// eslint-disable-next-line ember/no-private-routing-service
		let router = this.owner.lookup('router:main');
		router.currentRoute = { queryParams: { entity_filters: 'task' } };

		this.server.get('/api/_/tickets/:id/tasks/:task_id', (schema, request) => {
			return schema.tasks.find(request.params.task_id);
		});

		this.owner.unregister('service:workload');
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task']);
		set(this, 'refreshMatrixData', () => { });

		const intl = this.owner.lookup('service:intl');
		const dangerSpy = spyFlashMessage('danger');

		// Mock task save (PUT) to return violated_business_rules (400).
		this.server.put('/api/_/tickets/:id/tasks/:task_id', {
			errors: {
				detail: {
					code: 'violated_business_rules',
					description: { field_is_mandatory: 'group_id' }
				}
			}
		}, 400);

		let [task1] = this.server.createList('task', 1, 'withTicketDisplayId', 'withAgent', 'withTicketTaskableType');

		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} @refreshMatrixData={{this.refreshMatrixData}} />`);

		await triggerEvent(this.element.querySelector(`[data-test-id="wlm-manage-assignment-card-display-id-${task1.id}"]`), 'mouseenter');
		await ManageAssignmentSlider.editAssignmentTrigger();
		await ManageAssignmentSlider.editForm.title.fillIn('Updated title');
		await ManageAssignmentSlider.saveEditForm();

		const expectedMessage = intl.t('fs.tickets.errors.violated_business_rules') + intl.t('fs.tickets.errors.business_rules_code.field_is_mandatory', { label: 'group_id' });
		assert.ok(dangerSpy.calledWith(expectedMessage), 'Error message matches BR violation');
	});

	test('it applies business rules remove options for group field', async function (assert) {
		stubCurrentAccount({ features: ['business_rules'], temp_features: ['itsm_task_business_rule'], isMultiWorkspaceMode: true });

		// Load agents_groups fixture for groups
		this.server.loadFixtures('agentsGroups');

		// Business rule to remove group 25 (Database Team) from group_id dropdown
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', {
			workspace_id: 2,
			condition_data: { all: [] },
			action_data: {
				action: [
					{ name: ['group_id'], property: 'remove', values: ['25'] }
				]
			}
		});

		this.set('closeSlider', () => { });
		this.set('updateModelSchema', () => { });
		this.set('assignmentToBeEdited', {
			entityName: 'task',
			humanDisplayId: 'TSK-220',
			id: 220,
			displayId: 220,
			isEditable: true,
			workspaceId: 2
		});

		await render(hbs`
			<UiComponents::UiModal @toggleModal={{true}} @defaultModal={{false}}
				@modalClassBindings="manage-assignment-slider"
				@closeOnOutsideClick={{false}} @sideModalDirection="right" @closeAction={{this.closeSlider}} as |modal|>
				<ModuleWorkloads::ManageAssignmentSlider::EditAssignment
					@updateModelSchema={{this.updateModelSchema}}
					@refreshMatrixData={{this.closeSlider}}
					@modalSlider={{modal}}
					@showBackLink={{true}}
					@assignment={{this.assignmentToBeEdited}}
					@cancelEditAssignment={{this.closeSlider}}
				/>
			</UiComponents::UiModal>
		`);

		// Open the group dropdown
		await ManageAssignmentSlider.editForm.group.openDropdown();

		// Get all group options text
		const groupOptions = ManageAssignmentSlider.editForm.group.allGroups.map(option => option.value);

		// Verify 'Database Team' (id: 25) is removed by BR
		assert.notOk(groupOptions.includes('Database Team'), 'Database Team should be removed by BR');

		// Verify 'Change Team' (id: 24) is still present
		assert.ok(groupOptions.some(option => option.includes('Change Team')), 'Change Team should still be present');
	});
});
