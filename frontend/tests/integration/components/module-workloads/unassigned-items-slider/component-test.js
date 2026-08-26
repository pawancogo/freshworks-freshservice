import moment from 'moment';
import Service from '@ember/service';
import ArrayProxy from '@ember/array/proxy';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import WorkloadSliderPage from 'freshservice/tests/pages/components/module-workloads/sliders';
import ticketTaskFields from 'freshservice/mirage/fixtures/ticket-task-fields';

import { resolve } from 'rsvp';
import { A } from '@ember/array';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { task, timeout } from 'ember-concurrency';
import { render, click } from '@ember/test-helpers';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";

const MOCK_WORKLOAD_SERVICE = Service.extend({
	init() {
		this._super(...arguments);
		this.allowedEntities = ['task', 'project_task', 'change', 'problem', 'release', 'ticket'];
		this.getAllowedEntityTypes = () => { return this.allowedEntities; };
		this.selectedEntityTypes = A(['task', 'project_task', 'change', 'problem', 'release', 'ticket'])
		this.hasEntities = true;
	},
	paginationCount: 0,
	sliderItemsList: A([]),
	sliderItemsBucket: A([]),
	sliderTotalData: A([]),
	fetchedPagesList: A([]),
	clearSliderItems() {
		this.sliderItemsBucket.clear();
	},
	updateSliderItemsList(list) {
		this.sliderItemsList = A([...list]);
	},
	updateSelectedEntityTypes(list) {
		this.selectedEntityTypes = A([...list]);
	},
	clearSliderList() {
		this.sliderItemsList.clear();
	},
	fetchCountInfo() {
		this.paginationCount = 3;
		return [
			{
				response: { count: 2 }
			},
			{
				response: {
					body: {
						meta: {
							total: 5
						}
					}
				}
			}
		]
	},
	clearSliderPaginatedData() {
		this.sliderTotalData.clear();
		this.fetchedPagesList.clear();
	},
	get selectedEntityTypesHash() {
		return this.getAllowedEntityTypes().filter((type) => {
			if (this.selectedEntityTypes.includes(type.value)) {
				return type;
			}
		});
	},
	getAllowedEntityTypes() {
		return this.allowedEntities.map((entity, index) => {
			return {
				id: index,
				label: entity,
				value: entity,
				hasAccess: true
			}
		});
	},

	fetchAssignments(modelName, infinityModelOptions) {
		this.setProperties({
			modelName,
			infinityModelOptions
		});
		return resolve(
			ArrayProxy.create({
				content: A([]),
				meta: {
					has_next: false
				}
			})
		);
	}
})

class MockService1 extends Service {
	changeFormFieldHash = Object.freeze({
		status: {
			choices: [
				{ id: 1, value: 'Open' },
				{ id: 2, value: 'Planning' },
				{ id: 3, value: 'Awaiting Approval' },
				{ id: 4, value: 'Pending Release' },
				{ id: 5, value: 'Pending Review' },
				{ id: 6, value: 'Closed' }
			]
		},
		priority: {
			choices: [
				{ id: 1, value: 'Low' },
				{ id: 2, value: 'Medium' },
				{ id: 3, value: 'High' },
				{ id: 4, value: 'Urgent' }
			]
		}
	});
	ticketFormFields = A([...ticketFormFields]);

	setModuleFormFieldsMeta(moduleName, meta) {
		this[`${moduleName}FormFieldsMeta`] = meta || {};
	}
	@task(function* () {
		yield timeout(50);
	}).restartable() fetchModuleFields;
}

const ROUTER_STUB = {
	queryParams: {
		entity_filters: 'change,release,ticket,task,project_task,problem'
	}
};

module('Integration | Component | module-workloads/unassigned-items-slider', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		set(this, 'refreshMatrixData', () => { });
		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		this.server.createList('task', 26);
		this.server.loadFixtures('users');
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({ 'ticketTaskFields': ticketTaskFields });
	});

	hooks.after(function () {
		this.owner.destroy("service:workload");
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:moduleFields");
		this.owner.destroy("service:current-account");
	});

	skip('it should render 30 assignment for the task type', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let assignementElements = this.element.querySelectorAll('.unassigned-assignment-card');
		let infinityLoaderEle = this.element.querySelectorAll('.assignment-card-loader');
		assert.equal(infinityLoaderEle.length, 1, 'Loader should be visible');
		assert.equal(assignementElements.length, 30, '30 assignemnt to be render');
	});

	test('it should fetch the changes list on change entity selected', async function (assert) {
		this.server.createList('change', 62);
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');
		await click('[data-test-id="view-query-form-submit"]');

		let task1 = this.server.db.changes.findBy({ 'id': 1 });

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.human_display_id}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1"]')
		assert.equal(titleEle.textContent.trim(), task1.ticket_subject);
	});

	test('it should fetch the tasks once filter is applied', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let statusDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[2];
		await click(statusDropdown);
		await click('[data-option-index="0"]');
		await click('[data-test-id="view-query-form-submit"]');
		assert.ok('Filter apply test passed');
	});

	test('it should fetch the project tasks on project task entity selected', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('project_task', 62);
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		await click('[data-test-id="view-query-form-submit"]');

		let task1 = this.server.db.projectTasks.findBy({ 'id': 1 });

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.key}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1"]')
		assert.equal(titleEle.textContent.trim(), task1.title);
	});

	test('it should fetch the tasks on due_date sorted', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup('service:workload');
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-by-option-due_date"]');
		let infinityModelOptions = workloadService.infinityModelOptions;
		assert.equal(workloadService.modelName, 'task', 'entity type should be task');
		assert.equal(infinityModelOptions.sortBy, 'due_date', 'sort by should be due_date');
		assert.equal(infinityModelOptions.sortOrder, 'asc', 'sort order should be ascending ');
		assert.equal(infinityModelOptions.per_page, '30', 'page size should be 30');
		assert.equal(infinityModelOptions.page, '1', 'page should be 1');
	});

	test('it should fetch the task on once sorted', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-test-id="view-query-form-submit"]');
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-by-option-created_at"]');
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;
		assert.equal(workloadService.modelName, 'task', 'entity type should be task');
		assert.equal(infinityModelOptions.sortBy, 'created_at', 'sort by should be created_at');
		assert.equal(infinityModelOptions.sortOrder, 'asc', 'sort order should be ascending ');
		assert.equal(infinityModelOptions.per_page, '30', 'page size should be 30');
		assert.equal(infinityModelOptions.page, '1', 'page should be 1');
	});

	test('it should fetch the tasks on once sort order change to decending sorted', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-order-option-desc"]');
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;
		assert.equal(workloadService.modelName, 'task', 'entity type should be task');
		assert.equal(infinityModelOptions.sortBy, 'created_at', 'sort by should be created_at');
		assert.equal(infinityModelOptions.sortOrder, 'desc', 'sort order should be descending ');
	});

	test('it should render empty state if data is empty', async function (assert) {
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['project_task']);
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let messageDom = this.element.querySelector('[data-test-id="wlm-mas-empty-state-message"]');
		assert.equal(messageDom.textContent.trim(), this.intl.t('fs.workload.unassigned_items.empty_list'));
	});

	test('it should additonal info in unassigned card in tasks', async function (assert) {
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.owner.register('service:moduleFields', MockService1);
		this.server.loadFixtures('tasks');
		let statusMapping = { 1: 'Open', 2: 'In progress', 3: 'Completed' };
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let task = this.server.db.tasks.findBy({ 'id': 219 });
		let statusValue = document.querySelector('[data-test-id="wlm-manage-unassignment-card-status-219"] .wlm-unassigned-info-value').innerText;
		assert.equal(statusValue, statusMapping[task.status], 'Status shown in card');
		let dueByValue = document.querySelector('[data-test-id="wlm-manage-unassignment-card-dueby-219"] .wlm-unassigned-info-value').innerText;
		assert.equal(dueByValue, moment(task.due_date).format('DD MMM, YYYY hh:mm A'), 'Due date shown for tasks');
	});

	test('it should additonal info in unassigned card in project tasks', async function (assert) {
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('project_task', 62);
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		await click('[data-test-id="view-query-form-submit"]');
		let projectTask = this.server.db.projectTasks.findBy({ 'id': 1 });
		let statusValue = document.querySelector('[data-test-id="wlm-manage-unassignment-card-status-1"] .wlm-unassigned-info-value').innerText;
		assert.equal(statusValue, projectTask.status, 'Status shown in card');
		let priorityValue = document.querySelector('[data-test-id="wlm-manage-unassignment-card-priority-1"] .wlm-unassigned-info-value').innerText;
		assert.equal(priorityValue, projectTask.priority, 'Due date shown for tasks');
	});


	test('it checks for all the fields for for task and projects', async function (assert) {
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);

		// --- TASK FIELDS --- //
		assert.dom('[data-test-field-name="group_id"]').exists();
		assert.dom('[data-test-field-name="work_type"]').exists();
		assert.dom('[data-test-field-name="task_status"]').exists();
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		// --- PROJECT FIELDS --- //
		assert.dom('[data-test-field-name="work_type"]').exists();
		assert.dom('[data-test-field-name="project_id"]').exists();
		assert.dom('[data-test-field-name="project_status"]').exists();
		assert.dom('[data-test-field-name="project_priority"]').exists();
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');
	});

	test('should hide project tasks for assume identity', async function (assert) {
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects'],
			isAssumedUser: true
		});
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		assert.equal(document.querySelectorAll('.ember-power-select-option').length, 5, 'Project task s will be removed from list');
	});

	test('should hide filter section for assume identity in requester with pm access case', async function (assert) {
		this.owner.register('service:moduleFields', MockService1);
		stubCurrentUser({
			privileges: ['view_projects'],
			isAssumedUser: true
		});
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		assert.dom('#view-query-form-trigger').doesNotExist();
	});

	test('it should render pagination when more data is loaded', async function (assert) {
		this.server.createList('ticket', 40);
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);

		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[1];
		await workTypeDropdown.click();
		await WorkloadSliderPage.unassignedTicketOption();
		await WorkloadSliderPage.applySliderFilter();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
		await WorkloadSliderPage.nextPageNav();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 10, 'Remaining card rendered in second page');
		await WorkloadSliderPage.prevPageNav();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
	});

	test('it should render bottom pagination when more data is loaded', async function (assert) {
		this.server.createList('ticket', 40);
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);

		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[1];
		await workTypeDropdown.click();
		await WorkloadSliderPage.unassignedTicketOption();
		await WorkloadSliderPage.applySliderFilter();
		assert.ok(WorkloadSliderPage.paginationDetails, 'Pagination details exist');
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
		await WorkloadSliderPage.bottomPaginationNext();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 10, 'Remaining card rendered in second page');
		await WorkloadSliderPage.bottomPaginationPrev();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
	});

	test('it should validate select all and indeterminate cases', async function (assert) {
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		await WorkloadSliderPage.selectAll();
		assert.ok(WorkloadSliderPage.checkedState, 'First Checkbox toggled');
		await WorkloadSliderPage.bulkAssignCardCheckbox[1].click();
		assert.ok(WorkloadSliderPage.indeterminateState, 'Select all checkbox is in indeterminate state');
	});

	test('it should check bulk actions exists', async function (assert) {
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		await WorkloadSliderPage.bulkAssignCardCheckbox[1].click();
		assert.ok(WorkloadSliderPage.pickupBtnExist, 'Pick up button exist');
		assert.ok(WorkloadSliderPage.assignToBtnExist, 'Pick up button exist');
	});

	test('it should validate pick up action', async function (assert) {
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		await WorkloadSliderPage.bulkAssignCardCheckbox[1].click();
		assert.ok(WorkloadSliderPage.pickupBtnExist, 'Pick up button exist');
		await WorkloadSliderPage.pickupBtn();
		assert.notOk(WorkloadSliderPage.indeterminateState, 'Select all checkbox is not in indeterminate state after pick up action');
	});

	test('it should validate assign to for tasks', async function (assert) {
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules'],
			temp_features: ['wlm_slider_bulk_assign'],
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects'],
			userData: {
				privileged_workspaces: {
					manage_tasks: [8, 11, 9, 12, 23]
				}
			}
		});
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @isSliderOpen={{true}} />`);
		await WorkloadSliderPage.bulkAssignCardCheckbox[1].click();
		await WorkloadSliderPage.assignToBtn();
		// Group option trigger
		await WorkloadSliderPage.agentGroupChoices[0].click();
		// Agent option trigger
		await WorkloadSliderPage.agentGroupChoices[WorkloadSliderPage.agentGroupChoices.length-1].click();
		assert.notOk(WorkloadSliderPage.indeterminateState, 'Select all checkbox is not in indeterminate state after pick up action');
	});

	test('it should validate assign to for changes', async function (assert) {
		this.server.createList('change', 40);
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @refreshMatrixData={{this.refreshMatrixData}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[1];
		await workTypeDropdown.click();
		await WorkloadSliderPage.UnassignedChangesOption();
		await WorkloadSliderPage.applySliderFilter();
		await WorkloadSliderPage.bulkAssignCardCheckbox[1].click();
		await WorkloadSliderPage.assignToBtn();
		// Agent option trigger
		await WorkloadSliderPage.agentGroupChoices[0].click();
		assert.notOk(WorkloadSliderPage.indeterminateState, 'Select all checkbox is not in indeterminate state after assign to action');
	});

	test('it should validate assign to for project_tasks', async function (assert) {
		this.server.createList('project_task', 40);
		this.owner.register('service:moduleFields', MockService1);
		let workloadService1 = this.owner.lookup('service:workload');
		workloadService1.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::UnassignedItemsSlider @refreshMatrixData={{this.refreshMatrixData}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[1];
		await workTypeDropdown.click();
		await WorkloadSliderPage.UnassignedProjectTaskOption();
		await WorkloadSliderPage.applySliderFilter();
		await WorkloadSliderPage.bulkAssignCardCheckbox[1].click();
		await WorkloadSliderPage.assignToBtn();
		// Agent option trigger
		await WorkloadSliderPage.agentGroupChoices[0].click();
		assert.notOk(WorkloadSliderPage.indeterminateState, 'Select all checkbox is not in indeterminate state after assign to action');
	});

});
