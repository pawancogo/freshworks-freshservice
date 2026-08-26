import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupHighCharts } from 'freshservice/tests/lib/test-helpers/setup-highcharts';

module('Integration | Component | module-dashboard/dashboard-widgets/widget-barchart', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupHighCharts(hooks);
	setupTranslations(hooks);

	const renderComponent = async function() {
		await render(hbs`
			<ModuleDashboard::DashboardWidgets::WidgetBarchart
				@widget={{this.widget}}
				@isEdit={{this.isEdit}}
			/>`);
		// Wait for highcharts to load and render
		await waitFor('.highcharts-container', { timeout: 5000 });
	};

	hooks.beforeEach(function() {
		// Set up default account (can be overridden in individual tests)
		stubCurrentAccount({
			temp_features: []
		});

		this.set('isEdit', false);
		this.set('widget', {
			widgetData: {
				module_type: 'tickets',
				category_type: 'workspace_id',
				category_label: 'Workspace',
				default_field: true,
				items_count: 25,
				module_url: '/a/tickets/',
				filter_type: 'all_tickets',
				chart_details: [
					{ id: 1, label: 'Workspace 1', count: 10, disabled: false },
					{ id: 2, label: 'Workspace 2', count: 8, disabled: false },
					{ id: 3, label: 'Workspace 3', count: 7, disabled: false }
				]
			},
			configData: {
				label: 'Tickets by Workspace'
			}
		});
	});

	test('[test-id: 61800436] bar chart generates transformed query hash for workspace_id when MSP multi-select enabled', async function(assert) {
		stubCurrentAccount({
			temp_features: ['msp_ws_multi_select']
		});

		await renderComponent();

		// Wait for chart to render and check the data points
		await waitFor('.highcharts-point', { timeout: 5000 });

		// Get the Highcharts instance from the rendered chart
		const chartElement = document.querySelector('.highcharts-container').parentElement;
		const chart = window.Highcharts.charts.find(c => c && c.renderTo === chartElement);

		assert.ok(chart, 'Chart should be rendered');
		assert.ok(chart.series[0].data.length > 0, 'Chart should have data points');

		// Check the first data point's link
		const firstPoint = chart.series[0].data[0];
		const link = firstPoint.link;

		assert.ok(link, 'Data point should have a link');
		assert.ok(link.includes('/a/tickets/all_tickets'), 'Link should include correct module URL');
		assert.ok(link.includes('query_hash='), 'Link should contain query_hash parameter');

		// Extract and verify the query hash
		const queryHashMatch = link.match(/query_hash=(.+)/);
		const queryHash = JSON.parse(decodeURIComponent(queryHashMatch[1]));

		assert.deepEqual(queryHash[0], {
			condition: 'workspace_id',
			operator: 'is_in',
			value: [{ id: 1 }],
			type: 'default'
		}, 'Query hash should be transformed to MSP multi-select format');
	});

	test('[test-id: 61801441] bar chart generates old format query hash for workspace_id when MSP multi-select disabled', async function(assert) {
		stubCurrentAccount({
			temp_features: []
		});

		await renderComponent();
		await waitFor('.highcharts-point', { timeout: 5000 });

		const chartElement = document.querySelector('.highcharts-container').parentElement;
		const chart = window.Highcharts.charts.find(c => c && c.renderTo === chartElement);
		const firstPoint = chart.series[0].data[0];
		const link = firstPoint.link;

		assert.ok(link.includes('/a/tickets/all_tickets'), 'Link should include correct module URL');
		assert.ok(link.includes('query_hash='), 'Link should contain query_hash parameter');

		const queryHashMatch = link.match(/query_hash=(.+)/);
		const queryHash = JSON.parse(decodeURIComponent(queryHashMatch[1]));

		assert.deepEqual(queryHash[0], {
			condition: 'workspace_id',
			operator: 'is',
			value: '1',
			type: 'default'
		}, 'Query hash should use old format without transformation');
	});

	test('[test-id: 61802201] bar chart should not transform workspace_id for TCPR modules other than tickets', async function(assert) {
		stubCurrentAccount({
			temp_features: ['msp_ws_multi_select']
		});

		this.set('widget.widgetData.module_type', 'changes');
		this.set('widget.widgetData.module_url', '/a/changes/');
		await renderComponent();
		await waitFor('.highcharts-point', { timeout: 5000 });

		const chartElement = document.querySelector('.highcharts-container').parentElement;
		const chart = window.Highcharts.charts.find(c => c && c.renderTo === chartElement);
		const firstPoint = chart.series[0].data[0];
		const link = firstPoint.link;

		assert.ok(link, 'Data point should have a link');
		assert.ok(link.includes('query_hash='), 'Link should contain query_hash parameter');

		const queryHashMatch = link.match(/query_hash=(.+)/);
		assert.ok(queryHashMatch, 'Query hash should match regex');

		const queryHash = JSON.parse(decodeURIComponent(queryHashMatch[1]));

		assert.equal(queryHash[0].operator, 'is', 'Changes should use is operator');
		assert.equal(queryHash[0].value, '1', 'Changes should not transform value');
	});

	test('[test-id: 61802202] bar chart does not transform non-workspace conditions', async function(assert) {
		stubCurrentAccount({
			temp_features: ['msp_ws_multi_select']
		});

		this.set('widget.widgetData.category_type', 'status');
		await renderComponent();
		await waitFor('.highcharts-point', { timeout: 5000 });

		const chartElement = document.querySelector('.highcharts-container').parentElement;
		const chart = window.Highcharts.charts.find(c => c && c.renderTo === chartElement);
		const firstPoint = chart.series[0].data[0];
		const link = firstPoint.link;

		assert.ok(link, 'Data point should have a link');
		assert.ok(link.includes('query_hash='), 'Link should contain query_hash parameter');

		const queryHashMatch = link.match(/query_hash=(.+)/);
		assert.ok(queryHashMatch, 'Query hash should match regex');

		const queryHash = JSON.parse(decodeURIComponent(queryHashMatch[1]));

		assert.equal(queryHash[0].condition, 'status', 'Condition should be status');
		assert.equal(queryHash[0].operator, 'is', 'Non-workspace conditions should use is operator');
		assert.equal(queryHash[0].value, '1', 'Non-workspace conditions should not transform value');
	});
});

