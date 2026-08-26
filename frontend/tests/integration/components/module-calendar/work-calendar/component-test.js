/* eslint-disable ember/no-private-routing-service, qunit/require-expect, ember/no-classic-classes */
import Service from '@ember/service';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import workCalendarPage from 'freshservice/tests/pages/components/module-calendar/work-calendar';

import { A } from '@ember/array';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { task, timeout } from 'ember-concurrency';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { render, waitFor, find, click, findAll, waitUntil, triggerEvent, settled } from '@ember/test-helpers';
import { setupFullCalendar } from 'freshservice/tests/lib/test-helpers/full-calendar';
import {
	getChangeCalendarAdditionalFieldNames,
	getDefaultFilterOptions
} from 'freshservice/constants/work-calender';

const ROUTER_STUB = {
	queryParams: {
		entity_type: 'task',
		user_id: '17',
		group_id: '6',
		agent_group_tab: 'agent'
	}
};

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

	setModuleFormFieldsMeta(moduleName, meta) {
		this[`${moduleName}FormFieldsMeta`] = meta || {};
	}
	getFormField(fieldName, module) {
		return this[`${module}FormFields`].findBy('name', fieldName);
	}
	@task(function* () {
		yield timeout(50);
	}).restartable() fetchModuleFields;
}

const MOCK_WORKLOAD_SERVICE = Service.extend({
	init() {
		this._super(...arguments);
		this.allowedEntities = ['task', 'project_task', 'change', 'problem', 'release', 'ticket'];
		this._isWorkloadEnabled = false;
	},
	get isWorkloadEnabled() {
		return this._isWorkloadEnabled;
	},
	getAllowedEntityTypes() {
		return this.allowedEntities.map((entity) => {
			return {
				label: entity,
				value: entity,
				hasAccess: true
			}
		});
	},
	setWorkloadEnabledState(state) {
		this._isWorkloadEnabled = state;
	}
})

const BASE_FEATURES = {
	features: ["oncall_scheduling", 'fr_project', 'itil_modules']
};

const emptyFunction = () => { };

module('Integration | Component | module-calendar/work-calendar', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupFullCalendar(hooks);

	hooks.beforeEach(async function () {
		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		this.set('updateTransitionState', emptyFunction);
		this.server.loadFixtures('users');
		router.setupRouter();
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});

		this.moduleFields = this.owner.lookup('service:module-fields');

		stubCurrentAccount(BASE_FEATURES);
	});

	hooks.afterEach(function () {
		if (window.localStorage) {
			window.localStorage.clear();
		}
		if (window.sessionStorage) {
			window.sessionStorage.clear();
		}
		resetStorages();
	});

	test('it should render with fullcalendar plugins', async function (assert) {
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// await timeout(100);
		await waitFor('#fullcalendar_container');
		assert.dom('[id="fullcalendar_container"]').exists('should render the fullcalendar in the dom');
	});

	test('should render calendar switcher component', async function (assert) {
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		let triggerEle = find('[data-test-id="calendar-type-switcher-dropdown-trigger"]');
		assert.ok(triggerEle, 'should exist calendar-type-switcher trigger element');
		assert.equal(triggerEle.textContent.trim(), this.intl.t('fs.calendar.types.work'))
	});

	test('should render agent-group toggler component', async function (assert) {
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		let agentTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-agent-btn"]');
		let groupTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-group-btn"]');
		assert.true(agentTogglerBtn.classList.contains('btn-primary'));
		assert.false(groupTogglerBtn.classList.contains('btn-primary'));
		let selectedOption = this.element.querySelector('.agent-group-toggler-container .ember-power-select-selected-item');
		assert.ok(selectedOption);
		assert.equal(selectedOption.textContent.trim(), `Support Man (${this.intl.t('fs.common.me')})`);
	});

	test('should render entity type switcher component', async function (assert) {
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		let triggerEle = this.element.querySelector('[data-test-id="wlm-mas-entity-switcher-trigger"]');
		assert.equal(triggerEle.textContent.trim(), this.intl.t('fs.modules.tasks'), 'Entity type switcher rendered, selected value should be tasks')
	});

	test('should make api call on change agent changes', async function (assert) {
		let router = this.owner.lookup("router:main");
		let userId;
		router.currentRoute = {
			queryParams: {
				entity_type: 'task',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		this.set('updateTransitionState', ({ queryParams }) => {
			if (queryParams.user_id) userId = queryParams.user_id;
			assert.equal(userId, 1, 'user 1 should be selected for the agent')
		})
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
	});

	test('should make api call on enity type', async function (assert) {
		let router = this.owner.lookup("router:main");
		let userId;
		let entityType;
		router.currentRoute = {
			queryParams: {
				entity_type: 'release',
				user_id: '1',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		this.set('updateTransitionState', ({ queryParams }) => {
			if(queryParams.user_id) userId = queryParams.user_id;
			if(queryParams.entity_type) entityType = queryParams.entity_type;
			assert.equal(userId, 1, 'user 1 should be selected for the agent')
			assert.equal(entityType, 'release', 'Release should be the selected entity')
		})
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		// select agent from the dropdown
		await click('[data-test-id="wlm-mas-entity-switcher-trigger"]');
		await click('[data-test-id="wlm-mas-entity-switcher-option-release"]');
	});

	test('should switch to day view', async function (assert) {
		let router = this.owner.lookup("router:main");
		let userId;
		let entityType;
		router.currentRoute = {
			queryParams: {
				entity_type: 'release',
				user_id: '1',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		this.set('updateTransitionState', ({ queryParams }) => {
			if(queryParams.user_id) userId = queryParams.user_id;
			if(queryParams.entity_type) entityType = queryParams.entity_type;
			assert.equal(userId, 1, 'user 1 should be selected for the agent')
			assert.equal(entityType, 'release', 'release should be the selected entity')
		})
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		let weekBtn = this.element.querySelector('.fc-timeGridWeek-button');
		assert.true(weekBtn.classList.contains('fc-button-active'), 'week tab shoud be active');
		await click('.fc-timeGridDay-button');
		let dayBtn = this.element.querySelector('.fc-timeGridDay-button');
		assert.true(dayBtn.classList.contains('fc-button-active'), 'day tab shoud be active');
	});

	test('should switch to month view', async function (assert) {
		let router = this.owner.lookup("router:main");
		let userId;
		let entityType;
		router.currentRoute = {
			queryParams: {
				entity_type: 'release',
				user_id: '1',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		this.set('updateTransitionState', ({ queryParams }) => {
			if(queryParams.user_id) userId = queryParams.user_id;
			if(queryParams.entity_type) entityType = queryParams.entity_type;
			assert.equal(userId, 1, 'user 1 should be selected for the agent')
			assert.equal(entityType, 'release', 'Release should be the entity type')
		})
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		let weekBtn = this.element.querySelector('.fc-timeGridWeek-button');
		assert.true(weekBtn.classList.contains('fc-button-active'), 'week tab shoud be active');
		await click('.fc-dayGridMonth-button');
		let dayBtn = this.element.querySelector('.fc-dayGridMonth-button');
		assert.true(dayBtn.classList.contains('fc-button-active'), 'month tab shoud be active');
	});


	test('should render the calendar event of type task', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching taks in calendar' });

		let taskEventsRendered = findAll('.calendar-wrap-event-task');
		assert.ok(taskEventsRendered.length, 'Task event should be rendered');
	});

	test('should show quick info for the task and show & hide the tooltip on mouse events', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		this.server.loadFixtures('ticketTaskFields');
		this.server.loadFixtures('problemTaskFields');
		this.server.loadFixtures('changeTaskFields');
		this.server.loadFixtures('releaseTaskFields');
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching taks in calendar' });

		let taskEventsRendered = findAll('.calendar-wrap-event-task');
		let firstEvent = taskEventsRendered[0];
		await triggerEvent(firstEvent, 'mouseover');
		await triggerEvent(firstEvent, 'mouseenter');

		let eventContentDiv = firstEvent.querySelector('.calendar-wrap-event-content');

		let taskId = eventContentDiv.dataset.eventId;
		let store = this.owner.lookup('service:store');
		let taskRecord = store.peekRecord('task', taskId)
		let quickInfo = find('.calendar-tooltip-content-work');
		let tooltip;
		assert.ok(quickInfo);
		assert.equal(quickInfo.querySelector('.calendar-tooltip-header-title').textContent.trim(), `${taskRecord.humanDisplayId} - ${taskRecord.title}`, 'title should be render in the quick info')

		tooltip = document.querySelector('.calendar-tooltip');
		assert.ok(tooltip, 'Tooltip should exist in the DOM');

		await triggerEvent(tooltip, 'mouseenter');
		assert.strictEqual(window.getComputedStyle(tooltip).visibility, 'visible', 'Tooltip should stay visible when hovered over');

		await triggerEvent(firstEvent, 'mouseleave');
		await triggerEvent(tooltip, 'mouseleave');
		
		await waitUntil(() => {
			let tooltip = document.querySelector('.calendar-tooltip');
			return tooltip && window.getComputedStyle(tooltip).visibility === 'hidden';
		}, { 
			timeout: 1000, 
			timeoutMessage: 'Tooltip not hidden within expected time' 
		});
		tooltip = document.querySelector('.calendar-tooltip');
		assert.equal(window.getComputedStyle(tooltip).visibility, 'hidden', 'Tooltip should be hidden after leaving both trigger and tooltip');

		// Cleanup check: Ensure listeners and tooltip instance are cleaned up
		await triggerEvent(firstEvent, 'destroyed');
		assert.notOk(this.owner.lookup('service:workload').tooltipInstance, 'Tooltip instance should be cleaned up');
	});

	test('should render the calendar event of type release', async function (assert) {
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'release',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });
		let eventsRendered = findAll('.calendar-wrap-event-release');
		assert.ok(eventsRendered.length, 'release events should be rendered in calendar');
	});

	test('should show quick info for the release', async function (assert) {
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'release',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		this.owner.register('service:moduleFields', MockService1);
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });

		let eventsRendered = findAll('.calendar-wrap-event-release');

		let firstEvent = eventsRendered[0];
		await triggerEvent(firstEvent, 'mouseover');
		await triggerEvent(firstEvent, 'mouseenter');
		let eventContentDiv = firstEvent.querySelector('.calendar-wrap-event-content');

		let releaseId = eventContentDiv.dataset.eventId;
		let store = this.owner.lookup('service:store');
		let entityRecord = store.peekRecord('release', releaseId)
		let quickInfo = find('.calendar-tooltip-content-work');
		assert.ok(quickInfo);
		assert.equal(quickInfo.querySelector('.calendar-tooltip-header-title').textContent.trim(), `${entityRecord.humanDisplayId} - ${entityRecord.subject}`, 'release title should be render in the quick info')
	});

	test('should render the calendar event of type change', async function (assert) {
		this.server.create('change',{ "planned_start_date": new Date().toISOString(), "planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),"planned_effort": "100h"});
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });
		let eventsRendered = findAll('.calendar-wrap-event-change');
		assert.ok(eventsRendered.length, 'Change event should be rendered in calendar');
	});

	test('should show quick info for the change', async function (assert) {
		this.server.create('change',{ "planned_start_date": new Date().toISOString(), "planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),"planned_effort": "100h"});
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });

		let eventsRendered = findAll('.calendar-wrap-event-change');

		let firstEvent = eventsRendered[0];
		// trigger mouse events
		await triggerEvent(firstEvent, 'mouseover');
		await triggerEvent(firstEvent, 'mouseenter');
		let eventContentDiv = firstEvent.querySelector('.calendar-wrap-event-content');

		let changeId = eventContentDiv.dataset.eventId;
		let store = this.owner.lookup('service:store');
		let entityRecord = store.peekRecord('change', changeId);
		let quickInfo = find('.calendar-tooltip-content-work');
		assert.ok(quickInfo);
		assert.equal(quickInfo.querySelector('.calendar-tooltip-header-title').textContent.trim(), `${entityRecord.humanDisplayId} - ${entityRecord.subject}`, 'change title should be render in the quick info')
	});

	test('should render the calendar event of type problem', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		this.owner.register('service:moduleFields', MockService1);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'problem',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });
		let eventsRendered = findAll('.calendar-wrap-event-problem');
		assert.ok(eventsRendered.length, 'problem events should be rendered in calendar');
	});

	test('should show quick info for the problem', async function (assert) {
		this.moduleFields = this.owner.lookup('service:module-fields');
		await this.moduleFields.fetchModuleFields.perform('problem');

		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		this.owner.register('service:moduleFields', MockService1);

		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);

		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'problem',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();

		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });

		let eventsRendered = findAll('.calendar-wrap-event-problem');

		let firstEvent = eventsRendered[0];
		// trigger mouse events
		await triggerEvent(firstEvent, 'mouseover');
		await triggerEvent(firstEvent, 'mouseenter');

		let eventContentDiv = firstEvent.querySelector('.calendar-wrap-event-content');
		let problemId = eventContentDiv.dataset.eventId;
		let store = this.owner.lookup('service:store');
		let entityRecord = store.peekRecord('problem', problemId);
		let quickInfo = find('.calendar-tooltip-content-work');

		assert.ok(quickInfo);
		assert.equal(quickInfo.querySelector('.calendar-tooltip-header-title').textContent.trim(), `${entityRecord.humanDisplayId} - ${entityRecord.subject}`, 'change title should be render in the quick info')
	});

	test('should render the calendar event of type project-task', async function (assert) {
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'project_task',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });
		let eventsRendered = findAll('.calendar-wrap-event-project_task');
		assert.ok(eventsRendered.length, 'project-task event should be rendered in calendar');
	});

	test('should show quick info for the project-task', async function (assert) {
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'project_task',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });

		let eventsRendered = findAll('.calendar-wrap-event-project_task');
		let firstEvent = eventsRendered[0];
		// trigger mouse events
		await triggerEvent(firstEvent, 'mouseover');
		await triggerEvent(firstEvent, 'mouseenter');
		let eventContentDiv = firstEvent.querySelector('.calendar-wrap-event-content');
		let projectTaskId = eventContentDiv.dataset.eventId;
		let store = this.owner.lookup('service:store');
		let entityRecord = store.peekRecord('issue', projectTaskId)
		let quickInfo = find('.calendar-tooltip-content-work');
		assert.ok(quickInfo);
		assert.equal(quickInfo.querySelector('.calendar-tooltip-header-title').textContent.trim(), `${entityRecord.key} - ${entityRecord.title}`, 'Project task title should be render in the quick info')
	});

	test('should disable plotting dates for project task', async function (assert) {
		let router = this.owner.lookup("router:main");
		this.owner.register('service:moduleFields', MockService1);
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		router.currentRoute = {
			queryParams: {
				entity_type: 'project_task',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @workloadEnabled={{true}} @updateTransitionState={{this.updateTransitionState}} />`);
		assert.notOk(document.querySelector('[data-test-id="calendar-plot-type"] .ember-power-select-trigger').getAttribute('aria-disabled'), 'Plotting dropdown should be enabled');
	});

	test('should disable plotting dates for change', async function (assert) {
		let router = this.owner.lookup("router:main");
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @workloadEnabled={{true}} @updateTransitionState={{this.updateTransitionState}} />`);
		assert.ok(document.querySelector('[data-test-id="calendar-plot-type"] .ember-power-select-trigger').getAttribute('aria-disabled'), 'Plotting dropdown should be disabled');
	});

	test('should disable plotting dates for release', async function (assert) {
		let router = this.owner.lookup("router:main");
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		router.currentRoute = {
			queryParams: {
				entity_type: 'release',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @workloadEnabled={{true}} @updateTransitionState={{this.updateTransitionState}} />`);
		assert.ok(document.querySelector('[data-test-id="calendar-plot-type"] .ember-power-select-trigger').getAttribute('aria-disabled'), 'Plotting dropdown should be disabled');
	});

	test('should disable plotting dates for ticket', async function (assert) {
		let router = this.owner.lookup("router:main");
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		router.currentRoute = {
			queryParams: {
				entity_type: 'ticket',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @workloadEnabled={{true}} @updateTransitionState={{this.updateTransitionState}} />`);
		assert.notOk(document.querySelector('[data-test-id="calendar-plot-type"] .ember-power-select-trigger').getAttribute('aria-disabled'), 'Plotting dropdown should be not be disabled');
	});


	test('should show plotting dates based on WLM turn on/off', async function (assert) {
		let router = this.owner.lookup("router:main");
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);
		router.currentRoute = {
			queryParams: {
				entity_type: 'project_task',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		assert.dom('[data-test-id="calendar-plot-type"]').exists('Plot dates option should be shown when workload is enabled');
	});

	test('should hide plotting dates based on WLM turn on/off', async function (assert) {
		let router = this.owner.lookup("router:main");
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		router.currentRoute = {
			queryParams: {
				entity_type: 'project_task',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		assert.dom('[data-test-id="calendar-plot-type"]').doesNotExist('Plot dates option should not be shown when workload is disabled');
	});

	test('should validate the reset functionality', async function (assert) {
		this.server.create('change',{ "planned_start_date": new Date().toISOString(), "planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),"planned_effort": "100h"});
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await workCalendarPage.statusDropdownClick();
		await workCalendarPage.statusChoiceClick();
		assert.equal(workCalendarPage.optionChoices, 6, 'Choice count is length 7');
		assert.false(workCalendarPage.applyFilterBtnState, 'Apply Filter is enabled');
		await workCalendarPage.resetTrigger();
		assert.equal(workCalendarPage.optionChoices, 5, 'Choice count is length 6');
		assert.true(workCalendarPage.applyFilterBtnState, 'Apply Filter is disabled post reset');
		// wait for loader to hide
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching relase in calendar' });
		let eventsRendered = findAll('.calendar-wrap-event-change');
		assert.ok(eventsRendered.length, 'Change event should be rendered in calendar');
	});

	test('should not call change and release APIs when entity type is all and due_by plot type is selected', async function (assert) {
		this.owner.register('service:workload', MOCK_WORKLOAD_SERVICE);
		let workloadService = this.owner.lookup("service:workload");
		workloadService.setWorkloadEnabledState(true);

		let changeApiCalled = false;
		let releaseApiCalled = false;

		this.server.get('/api/_/workload/changes', () => {
			changeApiCalled = true;
			return { "changes": [], "meta": { "has_next": false, "offset": 0 } };
		});

		this.server.get('/api/_/workload/releases', () => {
			releaseApiCalled = true;
			return { "releases": [], "meta": { "has_next": false, "offset": 0 } };
		});

		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				entity_type: 'all',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitFor('#fullcalendar_container');
		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching calendar data' });

		changeApiCalled = false;
		releaseApiCalled = false;

		await click('[data-test-id="calendar-plot-type"] .ember-power-select-trigger');
		await click('[data-option-index="1"]');

		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader after plot type change' });

		assert.false(changeApiCalled, 'Change API should not be called when due_by is selected with all entity type');
		assert.false(releaseApiCalled, 'Release API should not be called when due_by is selected with all entity type');
	});

	test('should prefill the applied filters in work calender when navigated from Change list with filters set', async function (assert) {
		const createdAt = this.moment.moment().subtract(1, 'days').toISOString();
		const createdAtStartDate = this.moment.moment().subtract(6, 'days').toISOString();
		const createdAtEndDate = new Date().toISOString();
		const plannedEndDate = this.moment.moment().add(4, 'days').toISOString();
		this.server.create('change', { created_at: createdAt, planned_start_date: new Date().toISOString(), planned_end_date: plannedEndDate, planned_effort: '96h' });

		// eslint-disable-next-line ember/no-private-routing-service
		const router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent',
				cache: true,
				fromEmber: true,
				emberQueryHash: JSON.stringify([{ condition: 'created_at', operator: 'is_greater_than', value: { from: createdAtStartDate, to: createdAtEndDate }, type: 'default' }])
			}
		};
		router.setupRouter();

		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);

		await waitUntil(() => {
			return find('.dhx-wrap-loader') === null;
		}, { timeout: 5000, timeoutMessage: 'unable to hide loader for fetching change in calendar' });
		let eventsRendered = findAll('.calendar-wrap-event-change');
		assert.ok(eventsRendered.length, 'Change event should be rendered in calendar');
	});

	test('[TC-61827605] hides CAB Meeting in Change schedule dropdown when cab_meeting feature is disabled (Growth + itil_modules)', async function (assert) {
		this.server.create('change', {
			planned_start_date: new Date().toISOString(),
			planned_end_date: new Date(new Date().getTime() + (5 * 24 * 60 * 60 * 1000)).toISOString(),
			planned_effort: '100h'
		});
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_change_lifecycle']
		});
		stubCurrentAccount({
			features: A(['oncall_scheduling', 'fr_project', 'itil_modules'])
		});
		let router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitUntil(() => find('.dhx-wrap-loader') === null, {
			timeout: 5000,
			timeoutMessage: 'unable to hide loader for fetching change in calendar'
		});
		await workCalendarPage.changeScheduleDropdownTrigger();
		await settled();
		assert.false(
			workCalendarPage.cabMeetingScheduleLinkIsPresent,
			'CAB Meeting schedule link should not render when cab_meeting feature is off'
		);
		assert.true(
			workCalendarPage.maintenanceWindowScheduleLinkIsPresent,
			'Maintenance window schedule link should still render'
		);
	});

	test('[TC-61827606] shows CAB Meeting in Change schedule dropdown when cab_meeting feature is enabled', async function (assert) {
		this.server.create('change', {
			planned_start_date: new Date().toISOString(),
			planned_end_date: new Date(new Date().getTime() + (5 * 24 * 60 * 60 * 1000)).toISOString(),
			planned_effort: '100h'
		});
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_change_lifecycle']
		});
		stubCurrentAccount({
			features: A(['oncall_scheduling', 'fr_project', 'itil_modules', 'cab_meeting'])
		});
		let router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitUntil(() => find('.dhx-wrap-loader') === null, {
			timeout: 5000,
			timeoutMessage: 'unable to hide loader for fetching change in calendar'
		});
		await workCalendarPage.changeScheduleDropdownTrigger();
		await settled();
		assert.true(
			workCalendarPage.cabMeetingScheduleLinkIsPresent,
			'CAB Meeting schedule link should render when cab_meeting feature is on'
		);
		assert.true(
			workCalendarPage.maintenanceWindowScheduleLinkIsPresent,
			'Maintenance window schedule link should still render'
		);
	});

	test('[TC-61827607] without cab_meeting — export modal shows three filter checkboxes (Changes + MW + Blackout, no CAB)', async function (assert) {
		this.server.create('change', {
			planned_start_date: new Date().toISOString(),
			planned_end_date: new Date(new Date().getTime() + (5 * 24 * 60 * 60 * 1000)).toISOString(),
			planned_effort: '100h'
		});
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_change_lifecycle']
		});
		stubCurrentAccount({
			features: A(['oncall_scheduling', 'fr_project', 'itil_modules'])
		});
		let router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitUntil(() => find('.dhx-wrap-loader') === null, {
			timeout: 5000,
			timeoutMessage: 'unable to hide loader for fetching change in calendar'
		});
		await workCalendarPage.exportToolbarButton();
		await settled();
		assert.true(workCalendarPage.exportCalendarFormIsPresent, 'Export modal should open');
		assert.equal(
			workCalendarPage.exportFilterCheckboxCount,
			3,
			'Without cab_meeting: itil_changes + maintenance_window + blackout_window only (no CAB export row)'
		);
		assert.false(workCalendarPage.exportCabMeetingCheckboxIsPresent, 'CAB Meeting checkbox should not be present in the export modal');
	});

	test('[TC-61827607] with cab_meeting — export modal shows four filter checkboxes including CAB Meeting', async function (assert) {
		this.server.create('change', {
			planned_start_date: new Date().toISOString(),
			planned_end_date: new Date(new Date().getTime() + (5 * 24 * 60 * 60 * 1000)).toISOString(),
			planned_effort: '100h'
		});
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_change_lifecycle']
		});
		stubCurrentAccount({
			features: A(['oncall_scheduling', 'fr_project', 'itil_modules', 'cab_meeting'])
		});
		let router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitUntil(() => find('.dhx-wrap-loader') === null, {
			timeout: 5000,
			timeoutMessage: 'unable to hide loader for fetching change in calendar'
		});
		await workCalendarPage.exportToolbarButton();
		await settled();
		assert.true(workCalendarPage.exportCalendarFormIsPresent, 'Export modal should open');
		assert.equal(
			workCalendarPage.exportFilterCheckboxCount,
			4,
			'With cab_meeting: itil_changes + maintenance_window + blackout_window + cab_meeting'
		);
		assert.true(workCalendarPage.exportCabMeetingCheckboxIsPresent, 'CAB Meeting checkbox should be present in the export modal');
	});

	test('[TC-61780292] without cab_meeting feature — filter should not have CAB Meeting checkbox', async function (assert) {
		this.server.create('change', {
			planned_start_date: new Date().toISOString(),
			planned_end_date: new Date(new Date().getTime() + (5 * 24 * 60 * 60 * 1000)).toISOString(),
			planned_effort: '100h'
		});
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_change_lifecycle']
		});
		stubCurrentAccount({
			features: A(['oncall_scheduling', 'fr_project', 'itil_modules'])
		});
		let router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitUntil(() => find('.dhx-wrap-loader') === null, {
			timeout: 5000,
			timeoutMessage: 'unable to hide loader for fetching change in calendar'
		});

		assert.false(workCalendarPage.cabMeetingFilterCheckboxIsPresent, 'CAB Meeting checkbox should not be present in the filter');
	});

	test('[TC-61780292] with cab_meeting feature — filter should have CAB Meeting checkbox', async function (assert) {
		this.server.create('change', {
			planned_start_date: new Date().toISOString(),
			planned_end_date: new Date(new Date().getTime() + (5 * 24 * 60 * 60 * 1000)).toISOString(),
			planned_effort: '100h'
		});
		stubCurrentUser({
			isAgent: true,
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_change_lifecycle']
		});
		stubCurrentAccount({
			features: A(['oncall_scheduling', 'fr_project', 'itil_modules', 'cab_meeting'])
		});
		let router = this.owner.lookup('router:main');
		router.currentRoute = {
			queryParams: {
				entity_type: 'change',
				user_id: '17',
				group_id: '6',
				agent_group_tab: 'agent'
			}
		};
		router.setupRouter();
		await render(hbs`<ModuleCalendar::WorkCalendar @updateTransitionState={{this.updateTransitionState}} />`);
		await waitUntil(() => find('.dhx-wrap-loader') === null, {
			timeout: 5000,
			timeoutMessage: 'unable to hide loader for fetching change in calendar'
		});

		assert.true(workCalendarPage.cabMeetingFilterCheckboxIsPresent, 'CAB Meeting checkbox should be present in the filter');
	});

	test('getChangeCalendarAdditionalFieldNames and getDefaultFilterOptions when cab_meeting feature is disabled', function (assert) {
		stubCurrentAccount({
			features: A(['itil_modules'])
		});
		let account = this.owner.lookup('service:current-account');
		assert.false(
			getChangeCalendarAdditionalFieldNames(account).some((f) => f.fieldName === 'cab_meeting'),
			'cab_meeting field name should be excluded when cab_meeting feature is disabled'
		);
		assert.false(
			getDefaultFilterOptions(account).some((f) => f.condition === 'cab_meeting'),
			'cab_meeting default filter option should be excluded when cab_meeting feature is disabled'
		);
	});

	test('getChangeCalendarAdditionalFieldNames and getDefaultFilterOptions when cab_meeting feature is enabled', function (assert) {
		stubCurrentAccount({
			features: A(['itil_modules', 'cab_meeting'])
		});
		let account = this.owner.lookup('service:current-account');
		assert.true(
			getChangeCalendarAdditionalFieldNames(account).some((f) => f.fieldName === 'cab_meeting'),
			'cab_meeting field name should be included when cab_meeting feature is enabled'
		);
		assert.true(
			getDefaultFilterOptions(account).some((f) => f.condition === 'cab_meeting'),
			'cab_meeting default filter option should be included when cab_meeting feature is enabled'
		);
	});
});
