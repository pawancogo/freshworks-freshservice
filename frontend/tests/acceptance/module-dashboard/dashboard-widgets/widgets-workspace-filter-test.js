import Response from 'ember-cli-mirage/response';

import { module, test } from 'qunit';
import { visit, currentURL, waitFor, waitUntil } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import window, { setupWindowMock } from 'ember-window-mock';

import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupHighCharts } from 'freshservice/tests/lib/test-helpers/setup-highcharts';
import { setupKbase } from 'freshservice/tests/lib/test-helpers/setup-kbase';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import * as autoImportGridstack from 'freshservice/utils/dynamic-auto-imports/gridstack';

import WIDGET_DATA_FIXTURES from 'freshservice/mirage/fixtures/dashboard/widget-data';
import TicketsList from 'freshservice/tests/pages/components/module-tickets/list';

const TEST_USER = {
	id: 1,
	userId: 1,
	hasDefaultDashboard: true,
	preferences: { ticket_ui_preference: 'table' },
	scopes: ['all_tickets'],
	privileges: ['manage_tickets', 'manage_agent_availability'],
};

const TEST_ACCOUNT = {
	id: 1,
	temp_features: ['msp_ws_multi_select'],
	features: ['round_robin', 'team_dashboard'],
	subscription: {
		subscription_plan: 'Enterprise',
		subscription_url: '/subscription'
	},
	accountData: {},
};

const WORKSPACE_ID = 8;
const DASHBOARD_ID = 1000008007;
const BAR_CHART_WIDGET_ID = 1000092029;
const PIE_CHART_WIDGET_ID = 1000092253;

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

module('Acceptance | module-dashboard | dashboard-widgets | widgets-workspace-filter', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);
	setupHighCharts(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		setupKbase((k) => k, (k) => k);

		// Setup WorkspaceStrategiesUtils mock (needed for tickets list filter component)
		window.WorkspaceStrategiesUtils = window.WorkspaceStrategiesUtils || {};
		Object.assign(window.WorkspaceStrategiesUtils, {
			getMultiSelectWorkspaceInputType: function () {
				return 'auto-complete';
			},
			getsearchVisiblityStrategy: function () {
				return 3;
			},
			getClientIdFromStrategy: function ({ clientId }) {
				return clientId;
			},
			getWorkspacesOfField: function () {
				return [];
			},
			canRemoveWorkspace: function () {
				return false;
			},
			getWorkspaceUrlConfig: function () {
				return { shouldAddWorkspaceParams: false, paramName: 'workspace_ids' };
			}
		});

		this.sinon = getSinonContext();
		this.store = this.owner.lookup('service:store');
		this.owner.lookup('service:moment').setLocale('en');

		// Prevent infinite polling loop in dashboard widgets
		const dashboardRoute = this.owner.lookup('route:dashboard.show');
		dashboardRoute.notToPollWidgetData = true;

		// Load fixtures
		this.server.loadFixtures('dashboards');
		this.server.loadFixtures('dashboard-details');
		this.server.loadFixtures('announcements');
		this.server.loadFixtures('ticket-form-fields');
		this.server.loadFixtures('ticket-filters');
		this.server.loadFixtures('ticket-table-headers');

		// Create users needed for dashboard
		this.server.createList('user', 1, { id: 1001109911, name: 'FS Agent' });
		this.server.createList('user', 1, { id: 1, name: 'Current User' });
		await this.store.findRecord('user', 1001109911);
		await this.store.findRecord('user', 1);

		// Mock required API endpoints
		this.server.get('/api/_/bootstrap/agents_groups', () => ({ agents: [], groups: [] }));

		this.server.get('/api/_/dashboards', (schema) => {
			return { dashboards: schema.db.dashboards };
		});

		// Stub Gridstack dynamic import
		const gridstackModule = await autoImportGridstack.default();
		this.sinon.stub(autoImportGridstack, 'default').resolves(gridstackModule);

		// Override dashboard GET endpoint
		this.server.get('/api/_/dashboards/:id', (schema, request) => {
			const dashboardId = request.params.id;
			const dashboard = dashboardId === 'default'
				? schema.db.dashboardDetails.findBy({ is_shared: false })
				: schema.db.dashboardDetails.find(+dashboardId);

			if (!dashboard) {
				return new Response(404, {}, { error: 'Dashboard not found' });
			}

			return {
				dashboard,
				meta: {},
				user: {
					id: 1001109911,
					name: 'FS agent'
				},
			};
		});

		// Create custom workspace filter widget data for bar chart
		const CUSTOM_BAR_CHART_WIDGET = {
			id: BAR_CHART_WIDGET_ID,
			widget_data: {
				filter_type: 'all_tickets',
				category_type: 'workspace_id',
				category_label: 'Workspace',
				field_type: 'default',
				default_field: true,
				items_count: 33,
				module_url: '/a/tickets/view/',
				module_type: 'tickets',
				chart_details: [
					{ id: WORKSPACE_ID, label: 'IT Support', count: 15 },
					{ id: 9, label: 'HR Support', count: 10 },
					{ id: 10, label: 'Finance', count: 8 },
				],
			},
		};

		// Create custom workspace filter widget data for pie chart
		const CUSTOM_PIE_CHART_WIDGET = {
			id: PIE_CHART_WIDGET_ID,
			widget_data: {
				filter_type: 'all_tickets',
				category_type: 'workspace_id',
				category_label: 'Workspace',
				field_type: 'default',
				default_field: true,
				items_count: 33,
				module_url: '/a/tickets/view/',
				module_type: 'tickets',
				chart_details: [
					{ id: WORKSPACE_ID, label: 'IT Support', count: 15 },
					{ id: 9, label: 'HR Support', count: 10 },
					{ id: 10, label: 'Finance', count: 8 },
				],
			},
		};

		// Override dashboard widget data endpoint with custom workspace filter data
		this.server.get('/api/_/dashboards/:id/widgets_data', (schema, request) => {
			const widgetCategory = request.queryParams.type;

			// Return all widgets with our custom modifications
			let allWidgets = WIDGET_DATA_FIXTURES.widgetRealData.map(widget => {
				// Replace widgets with custom workspace filter versions
				if (widget.id === BAR_CHART_WIDGET_ID) {
					return CUSTOM_BAR_CHART_WIDGET;
				}
				if (widget.id === PIE_CHART_WIDGET_ID) {
					return CUSTOM_PIE_CHART_WIDGET;
				}
				return widget;
			});

			// If requesting specific category, filter by category
			if (widgetCategory) {
				const dashboard = schema.db.dashboardDetails.find(+request.params.id);
				const widgetIdsInDashboard = dashboard?.widgets.map(w => w.id) || [];

				// Map widget type to category name
				const typeToCategory = {
					0: 'es_widget',
					1: 'es_widget',
					5: 'es_widget',
					2: 'leaderboard',
					4: 'agent_availability',
					7: 'freshvisual',
				};

				allWidgets = allWidgets.filter(widget => {
					const fixtureWidget = dashboard?.widgets.find(w => w.id === widget.id);
					return fixtureWidget && typeToCategory[fixtureWidget.type] === widgetCategory && widgetIdsInDashboard.includes(widget.id);
				});
			}

			return {
				widgets: allWidgets,
				last_dump_time: 1683228859,
				dashboard: { last_modified_since: 1683228842 },
			};
		});

		// Create tickets with different workspace IDs
		this.server.createList('ticket', 15, { workspace_id: WORKSPACE_ID, status: 2, type: 'Incident' });
		this.server.createList('ticket', 10, { workspace_id: 9, status: 2, type: 'Incident' });
		this.server.createList('ticket', 8, { workspace_id: 10, status: 2, type: 'Incident' });

		// Setup tickets list page endpoints
		this.server.get('/api/_/ticket_form_fields', () => {
			return {
				ticket_fields: this.server.db.ticketFormFields.filter(f => f.default_field),
				meta: {},
			};
		});

		this.server.get('/api/_/ticket_filters/:filter_id', (schema, request) => {
			return schema.ticketFilters.find(request.params.filter_id);
		});

		this.server.get('/api/_/ticket-association-fields', () => {
			return { ticket_association_fields: [] };
		});

		this.server.get('/api/_/locations/hierarchy_list', () => {
			return { locations: [] };
		});

		// Override tickets endpoint to filter by workspace_id from query_hash
		this.server.get('/api/_/tickets', (schema, request) => {
			const queryHash = JSON.parse(request.queryParams.query_hash);
			const workspaceCondition = queryHash.find(q => q.condition === 'workspace_id');
			const workspaceId = workspaceCondition.value[0].id;

			const tickets = schema.db.tickets.filter(ticket => ticket.workspace_id === workspaceId);

			return {
				tickets: tickets,
				meta: {
					total: tickets.length
				}
			};
		});

		clearStorages();
	});

	hooks.afterEach(function () {
		clearStorages();
	});

	// Helper function to find chart with workspace filter
	const findChartWithWorkspaceFilter = (chartType = null) => {
		let targetChart = null;
		let targetChartIndex = -1;

		if (!window.Highcharts || !window.Highcharts.charts) {
			return { targetChart, targetChartIndex };
		}

		window.Highcharts.charts.forEach((chart, index) => {
			if (!chart || !chart.series?.[0]?.data?.[0]) return;

			// Check chart type if specified
			if (chartType && chart.options?.chart?.type !== chartType) return;

			const link = chart.series[0].data[0].options.link;
			if (link && link.includes('workspace_id')) {
				targetChart = chart;
				targetChartIndex = index;
			}
		});

		return { targetChart, targetChartIndex };
	};

	// Helper function to verify workspace filter in URL
	const verifyWorkspaceFilterInURL = (assert) => {
		const finalURL = currentURL();
		assert.ok(
			finalURL.includes('/tickets/view/all_tickets'),
			'Successfully navigated to tickets list page'
		);

		const urlPartsMatch = finalURL.match(/\?(.+)/);
		const queryString = urlPartsMatch ? urlPartsMatch[1] : '';
		const urlParams = new URLSearchParams(queryString);
		const queryHashParam = urlParams.get('query_hash');
		assert.ok(queryHashParam, 'query_hash parameter exists in URL');

		const parsedQueryHash = JSON.parse(decodeURIComponent(queryHashParam));
		const workspaceFilter = parsedQueryHash.find(q => q.condition === 'workspace_id');

		assert.deepEqual(
			workspaceFilter,
			{
				condition: 'workspace_id',
				value: [{ id: WORKSPACE_ID }],
				operator: 'is_in',
				type: 'default',
			},
			'Workspace filter has correct format: value is array of objects with id, operator is is_in'
		);
	};

	// Helper function to verify tickets table
	const verifyTicketsTable = async (assert) => {
		await waitFor('#view-query-form-trigger', { timeout: 5000 });
		assert.ok(TicketsList.tableExists, 'Tickets table is rendered');
		await waitFor('#ember-table-component table tbody tr', { timeout: 10000 });
		assert.equal(TicketsList.numTableRows, 15, 'Tickets filtered by selected workspace');
	};

	test('[test-id: 61803449] Bar chart - clicking on workspace filter navigates to tickets list with correct workspace multi-select format', async function (assert) {
		assert.expect(7);

		// Visit dashboard page
		await visit(`/dashboard/${DASHBOARD_ID}`);
		assert.equal(currentURL(), `/dashboard/${DASHBOARD_ID}`, 'Dashboard page loaded successfully');

		// Wait for bar chart widget to render
		await waitFor('.gridstack-widget', { timeout: 10000 });
		await waitFor('[data-test-id*="widget-layout-1-"]', { timeout: 5000 });

		// Wait for Highcharts to be ready and find clickable bar
		const widgetSelector = '[data-test-id="widget-layout-1-custom-label"]';
		await waitFor(`${widgetSelector} .highcharts-series-0 .highcharts-point`, { timeout: 5000 });

		// Find the bar chart with workspace filter
		const { targetChart, targetChartIndex } = findChartWithWorkspaceFilter();
		assert.ok(targetChart, `Found bar chart with workspace filter (Chart ${targetChartIndex})`);

		// Click on the first bar by invoking Highcharts click handler
		const firstPoint = targetChart.series[0].data[0];
		const clickHandler = targetChart.series[0].options.events.click;
		clickHandler.call(targetChart.series[0], { point: firstPoint });

		// Wait for URL to change to tickets list page
		await waitUntil(() => currentURL().includes('/tickets/view/all_tickets'), { timeout: 5000 });

		// Verify workspace filter in URL and tickets table
		verifyWorkspaceFilterInURL(assert);
		await verifyTicketsTable(assert);
	});

	test('[test-id: 61803884] Pie chart - clicking on workspace filter navigates to tickets list with correct workspace multi-select format', async function (assert) {
		assert.expect(7);

		// Visit dashboard page
		await visit(`/dashboard/${DASHBOARD_ID}`);
		assert.equal(currentURL(), `/dashboard/${DASHBOARD_ID}`, 'Dashboard page loaded successfully');

		// Wait for widgets to render
		await waitFor('.gridstack-widget', { timeout: 10000 });

		// Wait for Highcharts to render
		await waitUntil(() => window.Highcharts && window.Highcharts.charts && window.Highcharts.charts.length > 0, { timeout: 5000 });

		// Find the pie chart with workspace filter
		const { targetChart, targetChartIndex } = findChartWithWorkspaceFilter('pie');
		assert.ok(targetChart, `Found pie chart with workspace filter (Chart ${targetChartIndex})`);

		// Click on the first slice by invoking Highcharts click handler
		const firstPoint = targetChart.series[0].data[0];
		const clickHandler = targetChart.series[0].options.point?.events?.click ||
		                     targetChart.series[0].options.events?.click;
		clickHandler.call(firstPoint, { point: firstPoint });

		// Wait for URL to change to tickets list page
		await waitUntil(() => currentURL().includes('/tickets/view/all_tickets'), { timeout: 5000 });

		// Verify workspace filter in URL and tickets table
		verifyWorkspaceFilterInURL(assert);
		await verifyTicketsTable(assert);
	});
});
