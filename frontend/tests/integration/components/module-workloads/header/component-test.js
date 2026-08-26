import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import Workload from 'freshservice/tests/pages/components/module-workloads/workload';
import { resolve } from 'rsvp';
import { A } from '@ember/array';
import { module, test } from 'qunit';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS } from 'freshservice/constants/workload';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const emptyFunction = ()=>{}

const MOCK_FETCH_SERVICE = Service.extend({
	request(path, options) {
    let response = null;
    this.setProperties({
      path,
      options
    });
    if (path === 'workload/settings') {
      response = {
        'workload_settings': {
          'allocation_levels': {
            'low_workload': {
              'inclusive': false,
              'percentage': 80
            },
            'high_workload': {
              'inclusive': true,
              'percentage': 100
            }
          }
        }
      }
    }
  return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})
module('Integration | Component | module-workloads/header', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.router = this.owner.lookup('router:main');
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		this.router.currentRoute = { queryParams: { ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS,entity_filters:'problem,change,issue,task' } };
		this.model =  { ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters:'problem,change,ticket,release,task,project_task' };
		this.router.setupRouter();
		this.onTodayClick = emptyFunction
		this.onPrevClick = emptyFunction
		this.onNextClick = emptyFunction
		this.onChangeView = emptyFunction
		this.applyEntity = emptyFunction
		this.selectedHeaderEntities = A();
		this.toggleUnassignedSlider = ()=>{}
		this.resetFilter = emptyFunction
		this.changeSummaryView = emptyFunction
	});


	test('it should render the effort-switcher in header', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @toggleTimeline={{this.onPrevClick}}
		@changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} />`);
		assert.ok(Workload.effortSwitcher, 'Effort switcher is rendered');
	});


	test('it should render the legend-info in header', async function (assert) {
		 set(this,'router.currentRoute.queryParams.entity_filters','change,issue,problem,release,task,ticket');
		await render(hbs`<ModuleWorkloads::Header @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleTimeline={{this.onPrevClick}} @changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} />`);
		assert.ok(Workload.capacityLegend, 'Capacity Legend rendered');
		let entityBtn = Workload.dropdownTrigger[2];
		await entityBtn.click();
		await Workload.applyEntityFilter();
		await entityBtn.click();
		await Workload.cancelEntityFilter();
		await entityBtn.click();
	});

	test('it should render the entity-fitler in header', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @toggleTimeline={{this.onPrevClick}} @changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} />`);
		assert.ok(Workload.capacityHeaderEntityFilter, 'Capacity Header entity filter exists');
	});

	test('it should render the today option in header', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @toggleTimeline={{this.onPrevClick}} @changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} />`);
		assert.ok(Workload.todayTrigger, 'Today trigger exists');
	});

	test('it should render the unassigned option in header', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @toggleTimeline={{this.onPrevClick}} @changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} />`);
		assert.ok(Workload.unassignedTrigger, 'Unassigned trigger exists');
	});

	test('it should able to switch the effort dropdown', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @toggleTimeline={{this.onPrevClick}} @changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} @changeSummaryView={{this.changeSummaryView}} @resetFilter={{this.resetFilter}} />`);
		await Workload.effortSwitcherTrigger();
		// item assigned options
		await Workload.itemAssignedTrigger();
		assert.equal(Workload.effortSwitcherSelection, this.intl.t('fs.workload.headers.effort.item_assigned'));
	});

		test('it triggers indeterminate', async function (assert) {
		 set(this,'router.currentRoute.queryParams.entity_filters','issue,problem,release,task,ticket');
		await render(hbs`<ModuleWorkloads::Header @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @model={{this.model}} @onTodayClick={{this.onTodayClick}} @toggleTimeline={{this.onPrevClick}} @changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} @resetFilter={{this.resetFilter}} />`);

		let entityBtn = Workload.dropdownTrigger[2];
		await entityBtn.click();
		await Workload.taskCheckBox();
		assert.ok(Workload.checkboxIsIndeterminate, 'Is in indeterminate state');
	});

		test('it triggers effort view', async function (assert) {
		 set(this,'router.currentRoute.queryParams.entity_filters','issue,problem,release,task,ticket');
		await render(hbs`<ModuleWorkloads::Header @toggleUnassignedSlider={{this.toggleUnassignedSlider}} @model={{this.model}} @onTodayClick={{this.onTodayClick}} @changeSummaryView={{this.changeSummaryView}} @toggleTimeline={{this.onPrevClick}}
		@changeEffortView={{this.onChangeView}} @applyEntity={{this.applyEntity}}
		@selectedHeaderEntities={{this.selectedHeaderEntities}} @resetFilter={{this.resetFilter}} />`);

		let effortViewBtn = Workload.dropdownTrigger[0];
		await effortViewBtn.click();
		await Workload.itemAssignedTrigger();
		await effortViewBtn.click();
		assert.ok(Workload.effortSwitcherItemAssignedState, 'Item assigned is active');
	});


});
