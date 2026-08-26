import Service from '@ember/service';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import WorkloadSliderPage from 'freshservice/tests/pages/components/module-workloads/sliders';

import { A } from '@ember/array';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { task, timeout } from 'ember-concurrency';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";

const ROUTER_STUB = {
	queryParams: {
		entity_filters: 'change,release,ticket,task,project_task,problem'
	}
};

class MockModuleFieldsService extends Service {
	ticketFormFields = A([...ticketFormFields]);

	@task(function* () {
		yield timeout(50);
	}).restartable() fetchModuleFields;

	getFormField(fieldName) {
		return this.ticketFormFields.find((f) => f.name === fieldName);
	}
}
module('Integration | Component | module-workloads/cell-assignment-slider', function (hooks) {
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
		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		this.server.loadFixtures('users');
		this.server.loadFixtures('ticketFormFields');
		this.owner.register('service:module-fields', MockModuleFieldsService);
	});

	test('it renders', async function (assert) {
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);

		let ele = this.element.querySelector('[data-test-id="wlm-mas-overview-allocation-status"]');
		assert.equal(ele.textContent.trim(), this.intl.t('fs.workload.cell.allocation_type.under_allocated'));
	});

	test('should hide project task choice during assume identity', async function (assert) {
		let currentUserService = this.owner.lookup('service:current-user');
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects'],
			isAssumedUser: true
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[0];
		await click(workTypeDropdown);
		assert.equal(document.querySelectorAll('.ember-power-select-option').length, 5, 'Project task s will be removed from list');
	});

	test('should hide filters for requesters with pm in assume identity', async function (assert) {
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		stubCurrentUser({
			privileges: ['view_projects'],
			isAssumedUser: true
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		assert.dom('#view-query-form-trigger').doesNotExist();
	});

	test('should load changes', async function (assert) {
		this.server.createList('change', 62);
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		let workTypeDropdown = document.querySelectorAll('.ember-basic-dropdown-trigger')[0];
		await click(workTypeDropdown);
		await click('[data-option-index="1"]');
		await click('[data-test-id="view-query-form-submit"]');
		assert.dom('.assignment-card').exists();
	});

	test('it should toggle the slider filter', async function (assert) {
		this.server.createList('change', 62);
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		assert.dom('[data-test-id="view-query-form-section"]').exists();
		await click('#view-query-form-trigger');
		assert.dom('[data-test-id="view-query-form-section"]').doesNotExist();
	});

	test('it should have pagination when bulk assign feature is enabled', async function (assert) {
		this.server.createList('change', 62);
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		assert.ok(WorkloadSliderPage.paginationDetails, 'Pagination details exist');
	});

	test('it should have paginate to next and prev pages', async function (assert) {
		this.server.createList('ticket', 40);
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[0];
		await workTypeDropdown.click();
		await WorkloadSliderPage.cellSliderTicketOption();
		await WorkloadSliderPage.applySliderFilter();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
		await WorkloadSliderPage.nextPageNav();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 10, 'Remaining card rendered in second page');
		await WorkloadSliderPage.prevPageNav();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
	});

	test('it should have bottom pagination to next and prev pages', async function (assert) {
		this.server.createList('ticket', 40);
		let currentUserService = this.owner.lookup('service:current-user');
		let momentService = this.owner.lookup('service:moment');
		let cellDate = momentService.moment();
		let workloadService = this.owner.lookup('service:workload');
		workloadService.updateSelectedEntityTypes(['task', 'change', 'release', 'problem', 'ticket']);
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.setProperties({
			entityFilters: 'release',
			cellSelectedUserId: currentUserService.userId,
			showCellLevelSlider: true,
			cellClickData: {
				workItemDate: cellDate.format('D MMMM YYYY'),
				period: `${cellDate.startOf('day').toISOString()},${cellDate.clone().endOf('day').toISOString()}`,
				cellData: ['50%'],
				effortType: 'percent',
				sliderStatus: {
					objClass: "under",
					status: 3
				}
			}
		})

		await render(hbs`
    <ModuleWorkloads::CellAssignmentSlider @entityFilters={{this.entityFilters}} @userId={{this.cellSelectedUserId}}
      @isSliderOpen={{this.showCellLevelSlider}} @cellClickData={{this.cellClickData}} />`);
		let workTypeDropdown = WorkloadSliderPage.workTypeCollection[0];
		await workTypeDropdown.click();
		await WorkloadSliderPage.cellSliderTicketOption();
		await WorkloadSliderPage.applySliderFilter();
		assert.ok(WorkloadSliderPage.paginationDetails, 'Pagination details exist');
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
		await WorkloadSliderPage.bottomPaginationNext();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 10, 'Remaining card rendered in second page');
		await WorkloadSliderPage.bottomPaginationPrev();
		assert.equal(WorkloadSliderPage.assignmentCard.length, 30, 'Thirty card rendered in first page');
	});

});
