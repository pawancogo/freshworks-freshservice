import moment from 'moment';
import Service from '@ember/service';
import ArrayProxy from '@ember/array/proxy';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import ticketTaskFields from 'freshservice/mirage/fixtures/ticket-task-fields';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import WorkloadSliderPage from 'freshservice/tests/pages/components/module-workloads/sliders';

import { resolve } from 'rsvp';
import { A } from '@ember/array';
import { set } from '@ember/object';
import { module, skip, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { task, timeout } from 'ember-concurrency';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { render, click, find, findAll, waitUntil, triggerEvent } from '@ember/test-helpers';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';

const setupEditFormData = (context) => {
	let model = {};
	let MOCK_DATA = {
		custom_fields: { cust_sec_parent_dd_2: null }
	};
	Object.keys(MOCK_DATA).forEach(function (key) {
		model[key] = MOCK_DATA[key]['modelValue'] || MOCK_DATA[key]['value'];
	});
	context.server.createList('ticket', 10, { type: 'Incident', ...model });
	set(context, 'store', context.owner.lookup('service:store'));
	ticketFormFields.forEach(field => {
		field.id = field.id.toString();
	})
	context.store.pushPayload({ 'ticketFormFields': ticketFormFields });
}

const MOCK_WORKLOAD_SERVICE = Service.extend({
	init() {
		this._super(...arguments);
		this.allowedEntities = A(['task', 'project_task', 'change', 'problem', 'release', 'ticket']);
		this.clearSliderPaginatedData = () => { };
		this.getAllowedEntityTypes = () => { return this.allowedEntities; };
		this.clearEntityPaginatedLoadTracker = () => { };
		this.hasEntities = true;
	},
	paginationCount: 0,
	sliderItemsList: A([]),
	sliderItemsBucket: A([]),
	sliderTotalData: A([]),
	fetchedPagesList: A([]),
	selectedEntityTypes: A(['task', 'project_task', 'change', 'problem', 'release', 'ticket']),
	updateSliderItemsList(list) {
		this.sliderItemsList = A([...list]);
	},
	clearSliderList() {
		this.sliderItemsList.clear();
	},
	clearSliderItems() {
		this.sliderItemsBucket.clear();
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
	updateSelectedEntityTypes(list) {
		this.selectedEntityTypes = A([...list]);
	},
	clearSliderPaginatedData() {
		this.sliderTotalData.clear();
		this.fetchedPagesList.clear();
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
	get selectedEntityTypesHash() {
		return this.getAllowedEntityTypes().filter((type) => {
			if (this.selectedEntityTypes.includes(type.value)) {
				return type;
			}
		});
	},
	getAssignmentsMetrics() {
		return resolve({
			total: 10,
			unplanned: 0,
			overdue: 2
		})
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

class MockModuleFieldsService extends Service {

	ticketFormFields = A(this.changeFieldType(ticketFormFields));
	ticketTaskFields = A(this.changeFieldType(ticketTaskFields));

	@task(function* () {
		yield timeout(50);
	}).restartable() fetchModuleFields;

	changeFieldType(payload) {
		return payload.map(field => {
			field.fieldType = field.field_type;
			field.nestedFields = field.nested_fields;
			return field;
		})
	}

	getFormField(fieldName) {
		return this.ticketFormFields.find((f) => f.name === fieldName);
	}
}

const getSelectedValues = (selector) => {
	let selectedOptions = [];
	document.querySelectorAll(selector).forEach(item => selectedOptions.push(item.innerText));
	return selectedOptions;
}

const ROUTER_STUB = {
	queryParams: {
		entity_filters: 'change,release,ticket,task,project_task,problem'
	}
};

const ROUTER_STUB_FILTER_APPLIED = {
	queryParams: {
		entity_filters: 'change,release,ticket,task,project_task'
	}
};
module('Integration | Component | module-workloads/manage-assignment-slider', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects'],
			isAssumedUser: false
		});

		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		this.server.loadFixtures('users');
		this.server.loadFixtures('ticketFormFields');
		this.server.loadFixtures('tasks');

		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({ 'ticketTaskFields': ticketTaskFields });
		set(this, 'refreshMatrixData', () => { });

		this.moduleFields = this.owner.lookup('service:module-fields');
		await this.moduleFields.fetchModuleFields.perform('problem');

		this.owner.register('service:module-fields', MockModuleFieldsService);
	});

	hooks.after(function () {
		this.owner.destroy("service:workload");
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:module-fields");
		this.owner.destroy("service:current-account");
	});

	test('it renders the slider component', async function (assert) {
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let overviewEle = this.element.querySelector('[data-test-id="wlm-mas-overview"]');
		assert.ok(overviewEle);
	});

	test('it should render 30 assignment for the task type', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('task', 30);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let assignementElements = this.element.querySelectorAll('.assignment-card');
		assert.ok(WorkloadSliderPage.sliderPaginationNextPresence, 'Pagination exist when count is  greater than 30');
		assert.equal(assignementElements.length, 30, '30 assignemnt to be render');
	});

	test('it should render assignment card', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let task1 = this.server.db.tasks.findBy({ 'id': 220 });
		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-220"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.human_display_id}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-220"]')
		assert.equal(titleEle.textContent.trim(), task1.title);
		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-219"]')
		assert.equal(psdEle.textContent.trim(), (task1.planned_start_date && moment(task1.planned_start_date).format('DD MMM, YYYY hh:mm A')) || `${this.intl.t('fs.common.planned_start_date')} ${this.intl.t('fs.common.not_set')}`);
		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-219"]')
		assert.equal(pedEle.textContent.trim(), (task1.planned_end_date && moment(task1.planned_end_date).format('DD MMM, YYYY hh:mm A')) || `${this.intl.t('fs.common.planned_end_date')} ${this.intl.t('fs.common.not_set')}`);
		let effortText = task1.planned_effort ? `Planned Effort: ${task1.planned_effort}` : `${this.intl.t('fs.workload.assignment.property.planned_effort')} ${this.intl.t('fs.common.not_set')}`;
		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-219"]')
		assert.equal(psEle.textContent.trim(), effortText);
	});

	test('it should fetch the changes list on change entity selected', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('change', 62);
		this.set('sliderItemsList', A([]));
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);

		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');
		await click('[data-test-id="view-query-form-submit"]');
		let task1 = this.server.db.changes.findBy({ 'id': 1 });

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.human_display_id}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1"]')
		assert.equal(titleEle.textContent.trim(), task1.ticket_subject);

		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-1"]')
		assert.equal(psdEle.textContent.trim(), (task1.planned_start_date && moment(task1.planned_start_date).format('DD MMM, YYYY hh:mm A')) || 'Planned Start Date: Not Set');

		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-1"]')
		assert.equal(pedEle.textContent.trim(), (task1.planned_end_date && moment(task1.planned_end_date).format('DD MMM, YYYY hh:mm A')) || this.intl.t('fs.common.planned_end_date') + ' ' + this.intl.t('fs.common.not_set'));

		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-1"]')
		let plannedEffortText = task1.planned_effort ? `${this.intl.t('fs.workload.assignment.property.planned_effort')}: ${task1.planned_effort}` : this.intl.t('fs.workload.assignment.property.planned_effort') + ' ' + this.intl.t('fs.common.not_set');
		assert.equal(psEle.textContent.trim(), plannedEffortText);
	});

	test('it should fetch the problems list on problem entity selected', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('problem', 62);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="3"]');
		await click('[data-test-id="view-query-form-submit"]');
		let task1 = this.server.db.problems.findBy({ 'id': 1 });

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.human_display_id}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1"]')
		assert.equal(titleEle.textContent.trim(), task1.ticket_subject);

		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-1"]')
		assert.equal(psdEle.textContent.trim(), (task1.planned_start_date && moment(task1.planned_start_date).format('DD MMM, YYYY hh:mm A')) || 'Planned Start Date: Not Set');

		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-1"]')
		assert.equal(pedEle.textContent.trim(), (task1.planned_end_date && moment(task1.planned_end_date).format('DD MMM, YYYY hh:mm A')) || this.intl.t('fs.common.planned_end_date') + ' ' + this.intl.t('fs.common.not_set'));

		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-1"]')
		let plannedEffortText = task1.planned_effort ? `${this.intl.t('fs.workload.assignment.property.planned_effort')}: ${task1.planned_effort}` : `${this.intl.t('fs.workload.assignment.property.planned_effort')} ${this.intl.t('fs.common.not_set')}`;
		assert.equal(psEle.textContent.trim(), plannedEffortText);
	});

	test('it should fetch the releases list on release entity selected', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('release', 62);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="4"]');
		await click('[data-test-id="view-query-form-submit"]');

		let task1 = this.server.db.releases.findBy({ 'id': 1 });

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.human_display_id}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1"]')
		assert.equal(titleEle.textContent.trim(), task1.ticket_subject);

		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-1"]')
		assert.equal(psdEle.textContent.trim(), (task1.planned_start_date && moment(task1.planned_start_date).format('DD MMM, YYYY hh:mm A')) || 'Planned Start Date: Not Set');

		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-1"]')
		assert.equal(pedEle.textContent.trim(), (task1.planned_end_date && moment(task1.planned_end_date).format('DD MMM, YYYY hh:mm A')) || this.intl.t('fs.common.planned_end_date') + ' ' + this.intl.t('fs.common.not_set'));

		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-1"]')
		let plannedEffortText = task1.planned_effort ? `${this.intl.t('fs.workload.assignment.property.planned_effort')}: ${task1.planned_effort}` : `${this.intl.t('fs.workload.assignment.property.planned_effort')} ${this.intl.t('fs.common.not_set')}`;
		assert.equal(psEle.textContent.trim(), plannedEffortText);
	});

	test('it should fetch the project tasks on project task entity selected', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('project_task', 62);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		await click('[data-test-id="view-query-form-submit"]');

		let task1 = this.server.db.projectTasks.findBy({ 'id': 1 });

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1"]')
		assert.equal(displayIdEle.textContent.trim(), `#${task1.key}`);

		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1"]')
		assert.equal(titleEle.textContent.trim(), task1.title);

		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-1"]')
		assert.equal(psdEle.textContent.trim(), (task1.start_date && moment(task1.start_date).format('DD MMM, YYYY hh:mm A')) || 'Planned Start Date: Not Set', 'should have planned_start_date');

		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-1"]')
		assert.equal(pedEle.textContent.trim(), (task1.due_by && moment(task1.due_by).format('DD MMM, YYYY hh:mm A')) || this.intl.t('fs.common.planned_end_date') + ' ' + this.intl.t('fs.common.not_set'), 'should have planned_end_date');

		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-1"]')
		let plannedEffortText = task1.effort ? `${this.intl.t('fs.workload.assignment.property.planned_effort')}: ${task1.effort}` : `${this.intl.t('fs.workload.assignment.property.planned_effort')} ${this.intl.t('fs.common.not_set')}`;
		assert.equal(psEle.textContent.trim(), plannedEffortText);
	});

	test('it should fetch the all the items on planned_start_date sorted', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;
		// empty array will be set initially it indicates all work type
		assert.equal(workloadService.modelName, [].toString(), 'Entity type should be empty array');
		assert.equal(infinityModelOptions.sortBy, 'created_at', 'sort by should be planned_start_date');
		assert.equal(infinityModelOptions.sortOrder, 'asc', 'sort order should be ascending ');
		assert.equal(infinityModelOptions.per_page, '30', 'page size should be 30');
		assert.equal(infinityModelOptions.page, '1', 'page should be 1');
		assert.equal(infinityModelOptions.planType, 'all', 'planType should be all');
		assert.equal(infinityModelOptions.statusType, 'all', 'statusType should be all');
	});

	test('it should fetch the all modules on once sort order change to decending sorted', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-order-option-desc"]');
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;
		// empty array will be set initially it indicates all work type
		assert.equal(workloadService.modelName, [].toString(), 'Entity type should be empty array');
		assert.equal(infinityModelOptions.sortBy, 'created_at', 'sort by should be created_at');
		assert.equal(infinityModelOptions.sortOrder, 'desc', 'sort order should be descending ');
	});

	test('it should fetch the tasks once filter by planType unplanned', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);

		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let plannedCheckBox = document.querySelectorAll('[data-test-field-name="planned"]')[1].children[0];
		await click(plannedCheckBox);
		await click('[data-test-id="view-query-form-submit"]');
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;

		let planOptions = infinityModelOptions.queryHash.find(query => query.condition === 'planned');
		assert.equal(workloadService.modelName, [].toString(), 'Entity type should be empty array');
		assert.deepEqual(planOptions.value, ['false'], 'planType should be unplanned');
		assert.equal(infinityModelOptions.statusType, 'all', 'statusType should be all');
	});

	test('it should fetch the tasks once filter by statusType due today', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let stateCheckBox = document.querySelectorAll('[data-test-field-name="state"]')[2].children[1];
		await click(stateCheckBox);
		await click('[data-test-id="view-query-form-submit"]');
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;
		let stateOptions = infinityModelOptions.queryHash.find(query => query.condition === 'state');
		assert.equal(workloadService.modelName, [].toString(), 'Entity type should be empty array');
		assert.equal(infinityModelOptions.planType, 'all', 'planType should be all');
		assert.deepEqual(stateOptions.value, ['today'], 'statusType should be due_today');
	});

	test('it should fetch the tasks once filter by planType unplanned and statusType as overdue', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let stateCheckBox = document.querySelectorAll('[data-test-field-name="state"]')[1].children[1];
		await click(stateCheckBox);
		let plannedCheckBox = document.querySelectorAll('[data-test-field-name="planned"]')[1].children[0];
		await click(plannedCheckBox);
		await click('[data-test-id="view-query-form-submit"]');
		let workloadService = this.owner.lookup('service:workload');
		let infinityModelOptions = workloadService.infinityModelOptions;
		let stateOptions = infinityModelOptions.queryHash.find(query => query.condition === 'state');
		let planOptions = infinityModelOptions.queryHash.find(query => query.condition === 'planned');
		assert.equal(workloadService.modelName, [].toString(), 'Entity type should be empty array');
		assert.deepEqual(planOptions.value, ['false'], 'planType should be unplanned');
		assert.deepEqual(stateOptions.value, ['overdue'], 'statusType should be overdue');
	});

	test('it should render empty state if data is empty', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let messageDom = this.element.querySelector('[data-test-id="wlm-mas-empty-state-message"]');
		assert.equal(messageDom.textContent.trim(), this.intl.t('fs.workload.assignment.empty_list'));
	});

	test('should load more data for tasks on infinty scroll', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('task', 26);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let cardWithInfiLoaders = findAll('.assignment-card');
		assert.equal(cardWithInfiLoaders.length, 30, 'should have 30 assignment');
		let loaderCard = find('.assignment-card-loader')
		assert.notOk(loaderCard, 'should not have loader element in UI');
		await waitUntil(() => {
			return findAll('.assignment-card').length === 30;
		}, { timeoutMessage: 'infinity loader not appear in the dom' })
		cardWithInfiLoaders = findAll('.assignment-card');
		assert.equal(cardWithInfiLoaders.length, 30, 'should have 30 assignment');
	});

	test('it checks for the fields in entities', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'project_task', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		// --- TASK FIELDS --- //
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="0"]');
		assert.dom('[data-test-field-name="state"]').exists();
		assert.dom('[data-test-field-name="planned"]').exists();
		assert.dom('[data-test-field-name="work_type"]').exists();
		assert.dom('[data-test-field-name="task_status"]').exists();
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="0"]');
		await click('[data-test="wlm-slider-reset"]');
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		// --- PROJECT FIELDS --- //
		assert.dom('[data-test-field-name="state"]').exists();
		assert.dom('[data-test-field-name="planned"]').exists();
		assert.dom('[data-test-field-name="work_type"]').exists();
		assert.dom('[data-test-field-name="project_id"]').exists();
		assert.dom('[data-test-field-name="project_status"]').exists();
		assert.dom('[data-test-field-name="project_priority"]').exists();
		await click('[data-test="wlm-slider-reset"]')
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');
		// --- CHANGE FIELDS --- //
		assert.dom('[data-test-field-name="state"]').exists();
		assert.dom('[data-test-field-name="planned"]').exists();
		assert.dom('[data-test-field-name="work_type"]').exists();
		await click('[data-test="wlm-slider-reset"]')
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="3"]');
		// --- PROBLEM FIELDS --- //
		assert.dom('[data-test-field-name="state"]').exists();
		assert.dom('[data-test-field-name="planned"]').exists();
		assert.dom('[data-test-field-name="work_type"]').exists();
		await click('[data-test="wlm-slider-reset"]')
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="4"]');
		// --- RELEASE FIELDS --- //
		assert.dom('[data-test-field-name="state"]').exists();
		assert.dom('[data-test-field-name="planned"]').exists();
		assert.dom('[data-test-field-name="work_type"]').exists();
	});

	test('render fields based on multi select', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		// When the work type is empty, it should render only the common fields
		assert.dom('[data-test-field-name="priority"]').doesNotExist();

		// Select task, Status will be available along with common fields
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="0"]');
		assert.dom('[data-test-field-name="task_status"]').exists();

		// select PCR module along with task, only common fields will be shown
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');
		assert.dom('[data-test-field-name="task_status"]').doesNotExist();
		assert.dom('[data-test-field-name="priority"]').doesNotExist();
		assert.dom('[data-test-field-name="status"]').doesNotExist();
	});

	test('render fields based for TCPR multi select', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);

		// Select Change, Status, priority will be available along with common fields
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');
		assert.dom('[data-test-field-name="status"]').exists();
		assert.dom('[data-test-field-name="priority"]').exists();

		// Should hide status for TCPR modules when multi selected
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[2];
		await click(workTypeDropdown);
		await click('[data-option-index="3"]');
		assert.dom('[data-test-field-name="status"]').doesNotExist();

		// Should hide priority when any task module is selected
		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		assert.dom('[data-test-field-name="status"]').doesNotExist();
		assert.dom('[data-test-field-name="priority"]').doesNotExist();
	});

	test('should persist priority when only TCPR modules are selected', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);

		// Select Change
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[2];
		await click(workTypeDropdown);
		await click('[data-option-index="2"]');

		// Select Low and High priority values
		await selectChoose('[data-test-field-name="priority"]', '.ember-power-select-option', '0');
		await selectChoose('[data-test-field-name="priority"]', '.ember-power-select-option', '1');

		workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[2];
		await click(workTypeDropdown);
		await click('[data-option-index="3"]');
		let selectedValues = getSelectedValues('[data-test-field-name="priority"] .ember-power-select-multiple-option');
		assert.deepEqual(["Low", "High"], selectedValues, 'Selected Values when TCPR combination is selected');
	});

	skip('it should render all types of modules when slider is opened', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		this.server.createList('change', 10);
		this.server.createList('problem', 10);
		this.server.createList('release', 10);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		assert.dom('#wlm-card-TSK-219').exists();
		assert.dom('#wlm-card-CHN-1').exists();
		assert.dom('#wlm-card-PRB-1').exists();
		assert.dom('#wlm-card-REL-1').exists();
	});

	test('should hide filter when assumed identity', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'project_task', 'change', 'release', 'problem', 'ticket']);
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects'],
			isAssumedUser: true
		});
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[1];
		await click(workTypeDropdown);
		assert.equal(document.querySelectorAll('.ember-power-select-option').length, 5, 'Project task s will be removed from list');
	});

	test('should hide filters for requester with pm access during assume identity', async function (assert) {
		stubCurrentUser({
			privileges: ['view_projects'],
			isAssumedUser: true
		});
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		assert.dom('#view-query-form-trigger').doesNotExist();
	});

	test('it should show whether page level filter is applied', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB_FILTER_APPLIED;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		assert.ok(this.element.querySelector('#view-query-form-trigger').classList.contains('filter-active'));
	});

	test('it should not show whether page level filter is applied', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} />`);
		assert.ok(!this.element.querySelector('#view-query-form-trigger').classList.contains('filter-active'));
	});

	test('it should save edit form even though section fields are mandated and the parent field is empty', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		setupEditFormData(this);
		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @refreshMatrixData={{this.refreshMatrixData}} @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[2];
		await workTypeDropdown.click();
		await WorkloadSliderPage.ticketOption();
		await WorkloadSliderPage.applySliderFilter();
		let quickInfoCard = document.querySelector(`[data-test-id="wlm-manage-assignment-card-${this.server.db.tickets[0].id}"]`);
		await triggerEvent(quickInfoCard, 'mouseenter');
		await WorkloadSliderPage.editAssignmentTrigger();
		await WorkloadSliderPage.saveEditForm();
		assert.ok(WorkloadSliderPage.moduleListPresence, 'Edit form save without section field mandatory failure');
	});


	test('it should save edit form and move to list section', async function (assert) {
		let workloadService = this.owner.lookup('service:workload');
		this.server.createList('problem', 10);
		let router = this.owner.lookup("router:main");

		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @refreshMatrixData={{this.refreshMatrixData}} @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[1];
		await workTypeDropdown.click();
		await WorkloadSliderPage.problemOption();
		await WorkloadSliderPage.applySliderFilter();
		let quickInfoCard = document.querySelector(`[data-test-id="wlm-manage-assignment-card-${this.server.db.problems[0].id}"]`);
		await triggerEvent(quickInfoCard, 'mouseenter');
		await WorkloadSliderPage.editAssignmentTrigger();
		await WorkloadSliderPage.saveEditForm();
		assert.ok(WorkloadSliderPage.moduleListPresence, 'Edit form saved successfully');
	});

	test('it should render pagination in the manage assignment slider', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup('service:workload');
		let router = this.owner.lookup("router:main");

		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @refreshMatrixData={{this.refreshMatrixData}} @userId={{'12'}} @isSliderOpen={{true}} />`);
		assert.ok(WorkloadSliderPage.paginationBtnsExist);
	})

	test('it should navigate to next and prev page on pagination button clicks', async function (assert) {
		this.server.createList('ticket', 40);
		let workloadService = this.owner.lookup('service:workload');
		let router = this.owner.lookup("router:main");

		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @refreshMatrixData={{this.refreshMatrixData}} @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[2];
		await workTypeDropdown.click();
		await WorkloadSliderPage.ticketOption();
		await WorkloadSliderPage.applySliderFilter();
		assert.ok(WorkloadSliderPage.paginationDetails, 'Pagination details exist');
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
		await WorkloadSliderPage.nextPageNav();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 10, 'Remaining card rendered in second page');
		await WorkloadSliderPage.prevPageNav();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
	})

	test('it should navigate to next and prev page on bottom pagination button clicks', async function(assert) {
		this.server.createList('ticket', 40);
		let workloadService = this.owner.lookup('service:workload');
		let router = this.owner.lookup("router:main");

		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @refreshMatrixData={{this.refreshMatrixData}} @userId={{'12'}} @isSliderOpen={{true}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[2];
		await workTypeDropdown.click();
		await WorkloadSliderPage.ticketOption();
		await WorkloadSliderPage.applySliderFilter();
		assert.ok(WorkloadSliderPage.paginationDetails, 'Pagination details exist');
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
		await WorkloadSliderPage.bottomPaginationNext();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 10, 'Remaining card rendered in second page');
		await WorkloadSliderPage.bottomPaginationPrev();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
	});

	test('should open and edit the task from edit assignment from slider and save it', async function (assert) {
		const successToastrSpy = spyFlashMessage();
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task']);
		workloadService.setWorkloadEnabledState(true);
		// create task with ticket traits
		let tasks = this.server.createList('task', 10, 'withTicketDisplayId', 'withAgent', 'withTicketTaskableType');
		let task1 = tasks[0];
		await await render(hbs`<ModuleWorkloads::ManageAssignmentSlider @userId={{'12'}} @isSliderOpen={{true}} @refreshMatrixData = {{this.refreshMatrixData}} />`);
		let taskQuickInfo = this.element.querySelector(`[data-test-id="wlm-manage-assignment-card-display-id-${task1.id}"]`)
		await triggerEvent(taskQuickInfo, 'mouseenter');
		await WorkloadSliderPage.editAssignmentTrigger();
		assert.equal(task1.title, WorkloadSliderPage.editForm.title.value, 'should render the title in edit slider');
		await WorkloadSliderPage.editForm.title.fillIn('Update the task update value');
		await WorkloadSliderPage.saveEditForm();
		assert.ok(successToastrSpy.calledWith(this.intl.t('fs.applications.list.update_success')), 'should show success message');
		// pick task from store
		let emberTaskRecord = this.store.peekRecord('task', task1.id);
		assert.equal(emberTaskRecord.title, 'Update the task update value', 'should save in store');
	});
});
