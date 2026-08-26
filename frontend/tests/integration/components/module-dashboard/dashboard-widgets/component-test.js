import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, clearRender, waitUntil, find } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { dasherize } from '@ember/string';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupHighCharts } from 'freshservice/tests/lib/test-helpers/setup-highcharts';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { WIDGET_TYPES } from 'freshservice/constants/dashboard/widget-library';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import commonUtils from 'freshservice/utils/common';
import * as freshvisualConstants from 'freshservice/constants/dashboard/freshvisuals';
import { SAMPLE_DASHBOARD_IMG_PATH } from 'freshservice/constants/workspace/common';
import USERS_FIXTURES from 'freshservice/mirage/fixtures/users';
import AGENTS_GROUPS_FIXTURES from 'freshservice/mirage/fixtures/agents_groups';
import WIDGET_DATA_FIXTURES from 'freshservice/mirage/fixtures/dashboard/widget-data';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import WidgetCustomizationPage from 'freshservice/tests/pages/components/module-dashboard/widget-customization'
import * as autoImportGridstack from 'freshservice/utils/dynamic-auto-imports/gridstack';
import { unescapeHtml } from 'freshservice/utils/common';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA, CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA } from 'freshservice/mirage/fixtures/dashboard/widget-data-journeys';
import { DEFAULT_JOURNEY_ACTIVITIES_WIDGETS } from 'freshservice/mirage/fixtures/dashboard/widget-config';

const MOCK_DATA = {
	workspaceIds: [8, 9],
	dashboardIds: [1000008007],
	widgetIds: {
		barChart: [1000092029],
		donutChart: [1000092253],
		scorecards: [1000092028, 100009204567],
		leaderboard: [1000092031, 1000092032],
		agentAvailability: [1000092463],
		sla: [1000092465],
	},
	problem_widget_chart: [1000092230],
	problem_score_card: [1000092231],
	release_widget_chart: [1000092235],
	release_score_card: [1000092236],
}

const TEST_ACCOUNT = {
	temp_features: [],
	features: ['round_robin', 'team_dashboard'],
	subscription: {'subscription_url': '/subscription'},
	accountData: {},
}

const TEST_USER = {
	hasDefaultDashboard: true,
	privileges: ['manage_agent_availability'],
}

const MODIFIED_AGENTS_GROUPS = {
	agents: AGENTS_GROUPS_FIXTURES.agents,
	groups: [
		...AGENTS_GROUPS_FIXTURES.groups,
		{
			id: 20125344,
			name: 'Tech Team',
			agent_ids: [1],
			ocs_schedule_id: null,
			auto_ticket_assign: true,
		},
	]
};

async function findDashboard(dashboard_id) {
	const dashboard = await this.store.findRecord('dashboard', dashboard_id, {
		includeId: dashboard_id !== 'default',
		adapterOptions: {
			defaultDashboard: dashboard_id === 'default',
		}
	});

	const { widgets } = await dashboard.getWidgetData({ type: 'es_widget' });
	this.store.pushPayload({ widgets });

	return dashboard;
}

async function renderComponent(properties = {}) {
	const dashboard = properties.dashboard ||
		await findDashboard.bind(this)(properties.dashboard_id || MOCK_DATA.dashboardIds[0]);

	setProperties(this, { model: dashboard });
	await render(hbs`<ModuleDashboard::dashboardWidgets @dashboard={{this.model}} />`);
}

function findWidget(widgetType, label) {
	return WidgetCustomizationPage.widgetList.findOneBy('dataTestId', `widget-layout-${widgetType}-${dasherize(label)}`);
}

let gridstackModule = null;
async function waitForAllDynamicImports() {
		const stubDynamicImports = () => {
				this.sinon.stub(autoImportGridstack, 'default').resolves(gridstackModule);
		}

		if (gridstackModule) {
				return stubDynamicImports();
		}

		await Promise.all([
				autoImportGridstack.default(),
		]).then((data) => {
				gridstackModule = data[0];
				stubDynamicImports();
		});
}

module('Integration | Component | module-dashboard | dashboard-widgets', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupHighCharts(hooks);
	setupTranslations(hooks, {
		fs: {
			dashboard: {
				sample_dashboard: {
					preview_msg: `This dashboard is built on sample data. Checkout <button id="preview_dashboard_video" class="btn-link">how it works</button> or <button id="dismiss_sample_db_banner" class="btn-link">dismiss</button> to view real data`,
				}
			}
		}
	});

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		setProperties(this, {
			store: this.owner.lookup('service:store'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
			currentUser: this.owner.lookup('service:current-user'),
		});

		this.server.loadFixtures('dashboards');
		this.server.loadFixtures('dashboard-details');
		this.server.loadFixtures('announcements');
		this.server.createList('user', 1, { id: 1001109911, name: 'FS Agent' });
		this.server.createList('user', 1, { id: 1, name: 'Current User' });
		await this.store.findRecord('user', 1001109911);
		await this.store.findRecord('user', 1);
		this.server.get('/api/_/bootstrap/agents_groups', () => MODIFIED_AGENTS_GROUPS);

		this.owner.setupRouter();
		await waitForAllDynamicImports.bind(this)();
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render sample dashboard page properly', async function (assert) {
		const primaryWorkspaceTemplateType = 'it';
		stubCurrentUser({ hasDefaultDashboard: false });
		stubCurrentAccount({
			primaryWorkspaceTemplateType
		});
		await renderComponent.bind(this)();
		assert.ok(WidgetCustomizationPage.sampleDashboard.isTitleVisible, "Sample dashboard Title was visible");
		const imageSrc = '/a/assets/images/module-dashboard/new-sample-dashboard-it.jpg';
		assert.equal(WidgetCustomizationPage.sampleDashboard.previewImgSrc, imageSrc, "Preview image link should match");

		await WidgetCustomizationPage.sampleDashboard.clickHowItWorksBtn();
		assert.ok(WidgetCustomizationPage.sampleDashboard.isVideoDemoModalVisible, "Video Demo modal was visible");
		const EXPECTED_SAMPLE_VIDEO_LINK = 'https://freshchat.wistia.com/embed/iframe/p19djy39ru?videoFoam=true';
		assert.equal(WidgetCustomizationPage.sampleDashboard.videoSrc, EXPECTED_SAMPLE_VIDEO_LINK, "Video link should match");
	});

	test('MSP_ENV: Should render sample dashboard page properly for msp', async function (assert) {
		const primaryWorkspaceTemplateType = 'it';
		stubCurrentUser({ hasDefaultDashboard: false });
		stubCurrentAccount({
			primaryWorkspaceTemplateType,
			msp: true
		});
		await renderComponent.bind(this)();
		assert.ok(WidgetCustomizationPage.sampleDashboard.isTitleVisible, "Sample dashboard Title was visible");
		const imageSrc = '/a/assets/images/module-dashboard/msp/new-sample-dashboard.jpg';
		assert.equal(WidgetCustomizationPage.sampleDashboard.previewImgSrc, imageSrc, "Preview image link should match for msp mode");
	});

	test('Should show correct preview image url for esm_enhancements feature on sample dashboard', async function (assert) {
		const primaryWorkspaceTemplateType = 'it';
		stubCurrentUser({ hasDefaultDashboard: false });
		stubCurrentAccount({
			primaryWorkspaceTemplateType
		});
		await renderComponent.bind(this)();

		await WidgetCustomizationPage.sampleDashboard.clickHowItWorksBtn();
		assert.equal(WidgetCustomizationPage.sampleDashboard.previewImgSrc,
			SAMPLE_DASHBOARD_IMG_PATH[primaryWorkspaceTemplateType], "Video link should match");
	});

	test('Should dismiss sample dashboard', async function (assert) {
		stubCurrentUser({ hasDefaultDashboard: false });
		await renderComponent.bind(this)();

		await WidgetCustomizationPage.sampleDashboard.clickDismissSampleDashboard();
		assert.notOk(WidgetCustomizationPage.sampleDashboard.isTitleVisible, "Sample dashboard Title was not visible");
	});

	test('Should show correct ember url for scorecard widget card', async function (assert) {
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.scorecards[0]}`);
		const widget = findWidget(WIDGET_TYPES.scoreCard, CURRENT_WIDGET.name);
		const EXPECTED_LINK = `/tickets/view/${CURRENT_WIDGET.configData.filterId}?default_query=0`;
		assert.ok(widget.typeSpecificElements.cardLink.includes(EXPECTED_LINK), "Should show correct link on widget card");
	});

	test('Should not show leaderboard carousel if users count < 3', async function (assert) {
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.leaderboard[1]}`);
		const widget = findWidget(WIDGET_TYPES.leaderBoard, CURRENT_WIDGET.name);

		assert.notOk(widget.typeSpecificElements.isCarouselNavigationVisible, "Carousel was not visible");
	});

	test('Should show leaderboard carousel if users count is >= 3', async function (assert) {
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.leaderboard[0]}`);
		const widget = findWidget(WIDGET_TYPES.leaderBoard, CURRENT_WIDGET.name);
		assert.ok(widget.typeSpecificElements.isCarouselNavigationVisible, "Carousel was visible");
	});

	test('Should navigate between users in leaderboard carousel', async function (assert) {
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.leaderboard[0]}`);
		const widget = findWidget(WIDGET_TYPES.leaderBoard, CURRENT_WIDGET.name);
		assert.equal(widget.typeSpecificElements.currentUser.username,
			USERS_FIXTURES[0].name, "Active username should match");
		await widget.typeSpecificElements.clickNext();
		assert.equal(widget.typeSpecificElements.currentUser.username,
			USERS_FIXTURES[1].name, "navigate to next username");
		await widget.typeSpecificElements.clickNext();
		assert.equal(widget.typeSpecificElements.currentUser.username,
			USERS_FIXTURES[2].name, "Navigate to next username");
		await widget.typeSpecificElements.clickPrev();
		assert.equal(widget.typeSpecificElements.currentUser.username,
			USERS_FIXTURES[1].name, "Navigate to prev username");

		let currentIndex = widget.typeSpecificElements.userCards.toArray().findIndex(({ isCurrent }) => isCurrent);
		await widget.typeSpecificElements.userCards[currentIndex + 1].click();
		assert.equal(widget.typeSpecificElements.currentUser.username,
			USERS_FIXTURES[2].name, "Navigate to next username");
	});

	test('Should show agent_availability details modal on more Info click', async function (assert) {
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.agentAvailability[0]}`);
		const widget = findWidget(WIDGET_TYPES.agentAvailability, CURRENT_WIDGET.name);
		await widget.typeSpecificElements.clickMoreInfo();
		assert.ok(WidgetCustomizationPage.agentAvailabilityModal.isVisible, "Agent availability modal was visible");
		assert.equal(WidgetCustomizationPage.agentAvailabilityModal.title, CURRENT_WIDGET.name, "Modal title should match")
		assert.equal(WidgetCustomizationPage.agentAvailabilityModal.subTitle,
			this.intl.t('fs.dashboard.edit.agent-availability.round-robin', { name: CURRENT_WIDGET.widgetData.group }), "Modal subtitle should match");
		const EXPECTED_AGENT_NAMES = WIDGET_DATA_FIXTURES.widgetPreviewDetailsData.agent_availability.agents.map(({ name }) => name);
		const renderedAgentNames = WidgetCustomizationPage.agentAvailabilityModal.agents.map(({ name }) => name);
		assert.deepEqual(renderedAgentNames, EXPECTED_AGENT_NAMES, "Rendered agent names should match");
	});

	test('Should toggle switch for agent_availability details table', async function (assert) {
		const mockRequest = this.sinon.fake();
		this.server.post('/agents/1001109911/toggle_availability', mockRequest);
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.agentAvailability[0]}`);
		const widget = findWidget(WIDGET_TYPES.agentAvailability, CURRENT_WIDGET.name);
		await widget.typeSpecificElements.clickMoreInfo();
		await WidgetCustomizationPage.agentAvailabilityModal.agents[0].toggleSwitch();
		assert.ok(mockRequest.calledOnce, "Toggle api was called once");
	});

	test('Should show agent_availability details modal on more Info click with updated text', async function (assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['itsm_agent_avail_pref']});
		await renderComponent.bind(this)();
		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.agentAvailability[0]}`);
		const widget = findWidget(WIDGET_TYPES.agentAvailability, CURRENT_WIDGET.name);
		await widget.typeSpecificElements.clickMoreInfo();
		assert.ok(WidgetCustomizationPage.agentAvailabilityListModal.isVisible, "Agent availability modal was visible");
		assert.equal(WidgetCustomizationPage.agentAvailabilityListModal.title, this.intl.t('fs.dashboard.edit.agent-availability.agent_availability_title', { name: CURRENT_WIDGET.name }), "Modal title should match");
		assert.equal(WidgetCustomizationPage.agentAvailabilityListModal.subTitle,
			this.intl.t('fs.dashboard.edit.agent-availability.round-robin', { name: CURRENT_WIDGET.widgetData.group }), "Modal subtitle should match");
		const EXPECTED_AGENT_NAMES = WIDGET_DATA_FIXTURES.widgetPreviewDetailsData.agent_availability.agents.map(({ name }) => name);
		const renderedAgentNames = WidgetCustomizationPage.agentAvailabilityListModal.agents.map(({ name }) => name);
		assert.deepEqual(renderedAgentNames, EXPECTED_AGENT_NAMES, "Rendered agent names should match");
	});

	test('Should show agent preference for agent_availability details table', async function (assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['itsm_agent_avail_pref']});
		const mockRequest = this.sinon.fake();
		const updateAvailabilityApi = '/api/_/agents/1001109911/update_availability_mode';
		this.server.patch(updateAvailabilityApi, mockRequest);
		
		//rendering the component
		await renderComponent.bind(this)();

		//selecting first agent availability widget
		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.agentAvailability[0]}`);
		const widget = findWidget(WIDGET_TYPES.agentAvailability, CURRENT_WIDGET.name);

		//Clicking more info to open modal to list agents
		await widget.typeSpecificElements.clickMoreInfo();

		//Changing the Agent preference to first agent
		await FormFields.selectBasicDropdownByClassName(WidgetCustomizationPage.agentAvailabilityListModal.agents[0].agentPreference, this.intl.t('fs.dashboard.edit.agent-availability.controlled_automically'));

		//Verifying the mock api called once
		assert.ok(mockRequest.calledOnce, "Agent availability preference api was called once");
	});

	test('Should show error message when agent availability api fails when user update preference', async function (assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['itsm_agent_avail_pref']});
		const dangerFlash = spyFlashMessage("danger");
		const updateAvailabilityApi = '/api/_/agents/1001109911/update_availability_mode';
		this.server.patch(updateAvailabilityApi, (_, res) => {
			return res.status(500, { error: 'Internal Server Error' });
		});
		
		//rendering the component
		await renderComponent.bind(this)();

		//selecting first agent availability widget
		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.agentAvailability[0]}`);
		const widget = findWidget(WIDGET_TYPES.agentAvailability, CURRENT_WIDGET.name);

		//Clicking more info to open modal to list agents
		await widget.typeSpecificElements.clickMoreInfo();

		//Changing the Agent preference to first agent
		await FormFields.selectBasicDropdownByClassName(WidgetCustomizationPage.agentAvailabilityListModal.agents[0].agentPreference, this.intl.t('fs.dashboard.edit.agent-availability.controlled_automically'));

		//Verifying the mock api called once
		assert.ok(dangerFlash.calledOnce, "Agent availability preference api failed error message displayed");
	});

	test('Should show freshvisuals modal table view', async function (assert) {
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.sla[0]}`);
		const widget = findWidget(WIDGET_TYPES.sla, CURRENT_WIDGET.name);
		await FormFields.selectBasicDropdownByClassName(`widget-sla[data-test-id='${widget.dataTestId}'] .ember-basic-dropdown`,
			this.intl.t('fs.dashboard.edit.chart.table_view'));
		assert.equal(WidgetCustomizationPage.freshvisualsModal.title,
			CURRENT_WIDGET.configData.label, "Modal title should match");
		assert.ok(WidgetCustomizationPage.freshvisualsModal.isIframeVisible, "Iframe was visible");
	});

	skip('Should show table view for piechart/barchart', async function (assert) {
		await renderComponent.bind(this)();

		//eslint-disable-next-line
		for (let chartName of ['donutChart', 'barChart']) {
			const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds[chartName][0]}`);
			const widget = findWidget(WIDGET_TYPES[chartName], CURRENT_WIDGET.name);
			await FormFields.selectBasicDropdownByClassName(`gridstack-widget-wrap[data-test-id='${widget.dataTestId}'] .ember-basic-dropdown`,
				this.intl.t('fs.dashboard.edit.chart.table_view'));
			assert.ok(WidgetCustomizationPage.chartTableViewModal.isVisible, `Modal was visible for ${chartName}`);
			assert.ok(WidgetCustomizationPage.chartTableViewModal.isTableOnly, `Table view was displayed for ${chartName}`);
			const EXPECTED_CHART_DATA = CURRENT_WIDGET.widgetData.chart_details.map(({ label, count }) => ({ label, count: `${count}` }));
			const renderedChartData = WidgetCustomizationPage.chartTableViewModal.tableData.map(({ label, count }) => ({ label, count }));

			assert.deepEqual(renderedChartData, EXPECTED_CHART_DATA, `Chart table has proper data for ${chartName}`);
			await WidgetCustomizationPage.chartTableViewModal.closeModal();
			assert.notOk(WidgetCustomizationPage.chartTableViewModal.isVisible, `Modal was closed for ${chartName}`);
		}
	});

	skip('Should show chart in modal on `view all` btn click in piechart/barchart', async function (assert) {
		await renderComponent.bind(this)();

		//eslint-disable-next-line
		for (let chartName of ['donutChart', 'barChart']) {
			const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds[chartName][0]}`);
			const widget = findWidget(WIDGET_TYPES[chartName], CURRENT_WIDGET.name);
			await widget.typeSpecificElements.clickViewAll();

			assert.ok(WidgetCustomizationPage.chartTableViewModal.isVisible, `Modal was visible for ${chartName}`);
			assert.notOk(WidgetCustomizationPage.chartTableViewModal.isTableOnly, `table view was not displayed for ${chartName}`);

			await WidgetCustomizationPage.chartTableViewModal.closeModal();
		}
	});

	skip('Should check transitions on piechart title click', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		this.sinon.stub(commonUtils, 'openUrl');
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.donutChart[0]}`);
		const widget = findWidget(WIDGET_TYPES.donutChart, CURRENT_WIDGET.name);
		await widget.typeSpecificElements.clickTitle();
		assert.ok(this.router.transitionTo.calledOnce, "transitionTo function was called once")
		assert.deepEqual(
			this.router.transitionTo.getCall(0).args,
			[EMBER_ROUTES.tickets.view.name, CURRENT_WIDGET.widgetData.filter_type, { queryParams: { default_query: 0 } }],
			"transitionTo function was called with proper args",
		);
	});

	skip('Should check transitions on piechart title click - problems', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		this.sinon.stub(commonUtils, 'openUrl');
		await renderComponent.bind(this)({
			dashboard_id: 1000008008
		});

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.problem_widget_chart[0]}`);
		const widget = findWidget(WIDGET_TYPES.donutChart, CURRENT_WIDGET.name);
		await widget.typeSpecificElements.clickTitle();
		assert.ok(this.router.transitionTo.calledOnce, "transitionTo function was called once")
		assert.deepEqual(
			this.router.transitionTo.getCall(0).args,
			[EMBER_ROUTES.problems.view.name, CURRENT_WIDGET.widgetData.filter_type, { queryParams: { default_query: 0 } }],
			"transitionTo function was called with proper args",
		);

		const CURRENT_WIDGET_SCORECARD = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.problem_score_card[0]}`);
		const scWidget = findWidget(WIDGET_TYPES.scoreCard, CURRENT_WIDGET_SCORECARD.name);
		const EXPECTED_LINK = `/problems/view/${CURRENT_WIDGET_SCORECARD.configData.filterId}?default_query=0`;
		assert.ok(scWidget.typeSpecificElements.cardLink.includes(EXPECTED_LINK), "Should show correct link on widget card");
	});

	test('Should check transitions on piechart title click - release', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		this.sinon.stub(commonUtils, 'openUrl');
		await renderComponent.bind(this)({
			dashboard_id: 1000008010
		});

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.release_widget_chart[0]}`);
		const widget = findWidget(WIDGET_TYPES.donutChart, CURRENT_WIDGET.name);
		await widget.typeSpecificElements.clickTitle();
		assert.ok(this.router.transitionTo.calledOnce, "transitionTo function was called once")
		assert.deepEqual(
			this.router.transitionTo.getCall(0).args,
			[EMBER_ROUTES.releases.view.name, CURRENT_WIDGET.widgetData.filter_type, { queryParams: { default_query: 0 } }],
			"transitionTo function was called with proper args",
		);

		const CURRENT_WIDGET_SCORECARD = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.release_score_card[0]}`);
		const scWidget = findWidget(WIDGET_TYPES.scoreCard, CURRENT_WIDGET_SCORECARD.name);
		const EXPECTED_LINK = `/releases/view/${CURRENT_WIDGET_SCORECARD.configData.filterId}?default_query=0`;
		assert.ok(scWidget.typeSpecificElements.cardLink.includes(EXPECTED_LINK), "Should show correct link on widget card");

	});

	test('Should show refresh time message on freshvisuals widget properly', async function (assert) {
		this.sinon.stub(freshvisualConstants, 'FRESHVISUAL_DEFAULT_INTERVAL').get(() => 3);
		this.sinon.stub(freshvisualConstants, 'FRESHVISUAL_TIMER_TEXT_UPDATE_INTERVAL').get(() => 500);
		await renderComponent.bind(this)();

		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.sla[0]}`);
		const widget = findWidget(WIDGET_TYPES.sla, CURRENT_WIDGET.name);

		const uniqRefreshMessages = new Set();
		const timerObserver = new MutationObserver(function (mutations) {
			mutations.forEach(function (mutation) {
				uniqRefreshMessages.add(mutation.target.textContent);
			});
		});
		timerObserver.observe(
			document.querySelector(`[data-test-id='${widget.dataTestId}'] .timer_text`),
			{ characterData: true, subtree: true }
		);

		/*
				FRESHVISUAL_DEFAULT_INTERVAL = 3, FRESHVISUAL_TIMER_TEXT_UPDATE_INTERVAL = 500ms

				0 -> {time} mins ago -> 0 mins ago
				500 -> {time} mins ago -> 1 mins ago
				1000 -> {time} mins ago -> 2 mins ago
				1500 -> {time} mins ago -> 3 mins ago
				2000 -> {time} mins ago -> 0 mins ago
				2500 -> {time} mins ago -> 1 mins ago
				3000 -> {time} mins ago -> 2 mins ago
		*/
		await waitUntil(() => {
			return uniqRefreshMessages.size === 4;
		}, { timeout: 3000, timeoutMessage: 'Refresh time not showing properly on widget' });
		assert.ok(true, 'Refresh time showing properly on widget');

		timerObserver.disconnect();
	});

	test('Should show widget layout errors properly', async function (assert) {
		const dashboard = await findDashboard.bind(this)(MOCK_DATA.dashboardIds[0]);
		const CURRENT_WIDGET = dashboard.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.sla[0]}`);
		set(CURRENT_WIDGET.widgetData, 'error', 'widget_inaccessible');
		await renderComponent.bind(this)({ dashboard });

		const widget = findWidget(WIDGET_TYPES.sla, CURRENT_WIDGET.name);

		let renderedError = find(`[data-test-id='${widget.dataTestId}'] .widget--error-wrap`).textContent.trim();
		assert.equal(renderedError, `${CURRENT_WIDGET.configData.label} ${this.intl.t('fs.dashboard.widget_error.feature_unavailable')}`,
			"Should show proper feature_unavailable error for sla metrics widget")

		await clearRender();
		set(CURRENT_WIDGET.widgetData, 'error', 'custom');
		await renderComponent.bind(this)({ dashboard });
		renderedError = find(`[data-test-id='${widget.dataTestId}'] .widget--error-wrap`).textContent.trim();
		assert.equal(renderedError, `${CURRENT_WIDGET.configData.label} ${this.intl.t('fs.dashboard.widget_error.widget_filter')}`,
			"Should show proper filters error for sla metrics widget")
	});

	test('Should show the table view for pie chart and proper text for label with html entities', async function(assert){
		await renderComponent.bind(this)();
		const CURRENT_WIDGET = this.model.widgets.find(({ id }) => id === `${MOCK_DATA.widgetIds.donutChart[0]}`);
		const widget = findWidget(WIDGET_TYPES.donutChart, CURRENT_WIDGET.name);
		await FormFields.selectBasicDropdownByClassName(`gridstack-widget-wrap[data-test-id='${widget.dataTestId}'] .ember-basic-dropdown`,
		this.intl.t('fs.dashboard.edit.chart.table_view'));
		assert.ok(WidgetCustomizationPage.chartTableViewModal.isVisible, `Modal was visible for Pie Chart`);
		// check for last item which has label with html entities(&amp;)
		assert.equal(WidgetCustomizationPage.chartTableViewModal.tableData[6].label, unescapeHtml(CURRENT_WIDGET.widgetData.chart_details[6].label));
	})

	test('TC-61802952: Verify "In Progress Journey Activities" widget displays correct data', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['esm_jr_activity_dashboard']});

		this.server.get('/api/_/dashboards/:id/widgets_data', () => ({
			widgets: DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA,
		}));
		
		await renderComponent.bind(this)({ dashboard_id: 2501 });

		const scorecardMock = DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA[0];
		const scorecardModel = this.model.widgets.find(({ id }) => id === String(scorecardMock.id));
		const scorecardDOM = findWidget(WIDGET_TYPES.scoreCard, scorecardModel.name);

    assert.equal(scorecardDOM.typeSpecificElements.scorecardCount, scorecardMock.widget_data.count, 'In progress activities count is shown');
	});

	test('TC-61802953: Verify "In Progress Journey Request Activities by Status" widget displays correct data', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['esm_jr_activity_dashboard']});

		this.server.get('/api/_/dashboards/:id/widgets_data', () => ({
			widgets: DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA,
		}));
		
		await renderComponent.bind(this)({ dashboard_id: 2501 });

		assert.expect(10);

		const barchartMock = DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA[1];
		const barchartModel = this.model.widgets.find(({ id }) => id === String(barchartMock.id));
		const barchartDOM = findWidget(WIDGET_TYPES.barChart, barchartModel.name);

		barchartDOM.typeSpecificElements.chartItems.forEach((chartItem, index) => {
			// Only first 5 items are shown in the barchart unless it is a table view
			assert.equal(chartItem.count, barchartMock.widget_data.chart_details[index].count, `Bar chart item ${index + 1} count is shown`);
			assert.equal(chartItem.label, barchartMock.widget_data.chart_details[index].label, `Bar chart item ${index + 1} label is shown`);
		});
	});

	test('TC-61802954: Verify "In Progress Journey Request Activities by Activty Type" widget displays correct data', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['esm_jr_activity_dashboard']});

		this.server.get('/api/_/dashboards/:id/widgets_data', () => ({
			widgets: DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA,
		}));
		
		await renderComponent.bind(this)({ dashboard_id: 2501 });

		assert.expect(6);

		const piechartMock = DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA[2];
		const piechartModel = this.model.widgets.find(({ id }) => id === String(piechartMock.id));
		const piechartDOM = findWidget(WIDGET_TYPES.donutChart, piechartModel.name);

		piechartDOM.typeSpecificElements.chartItems.forEach((chartItem, index) => {
			// items with O count are not shown in the piechart
			assert.equal(chartItem.count, piechartMock.widget_data.chart_details[index].count, `Pie chart item ${index + 1} count is shown`);
			assert.equal(chartItem.label, piechartMock.widget_data.chart_details[index].label, `Pie chart item ${index + 1} label is shown`);
		});
	});

	test('TC-61802961: Verify User can access Journey Request Activities List Views from Dashboard widget', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['esm_jr_activity_dashboard']});

		this.server.get('/api/_/dashboards/:id/widgets_data', () => ({
			widgets: CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA,
		}));
		
		await renderComponent.bind(this)({ dashboard_id: 2502 });

		assert.expect(25);

		// scorecard link assertion
		const scorecardMock = CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA[0];
		const scorecardModel = this.model.widgets.find(({ id }) => id === String(scorecardMock.id));
		const scorecardDOM = findWidget(WIDGET_TYPES.scoreCard, scorecardModel.name);

    assert.ok(scorecardDOM.typeSpecificElements.cardLink.includes('/a/journeys/activities/view/all_activities'), 'Scorecard has link to In Progress Activities list view');

		// bar chart by JR Type link assertion
		const barchartByJRTypeMock = CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA[1];
		const barchartByJRTypeModel = this.model.widgets.find(({ id }) => id === String(barchartByJRTypeMock.id));
		const barchartByJRTypeDOM = findWidget(WIDGET_TYPES.barChart, barchartByJRTypeModel.name);

		barchartByJRTypeDOM.typeSpecificElements.chartItems.forEach((chartItem, index) => {
			// Only first 5 items are shown in the barchart unless it is a table view
			assert.ok(chartItem.link.includes('/a/journeys/activities/view/all_activities'), `${chartItem.label} bar has link to In Progress Activities list view`);

			const queryHash = JSON.parse(decodeURIComponent(chartItem.link.split('query_hash=')[1]))[0];
			const expectedQueryHash = {
				value: String(barchartByJRTypeMock.widget_data.chart_details[index].id),
				condition: 'journey_request_type',
				operator: 'is_in',
				type: "default",
				options: { column_name: 'journeyrequest.type' }
			};
			assert.deepEqual(queryHash, expectedQueryHash, `${chartItem.label} bar has proper queryHash`);
		});

		// pie chart by JR Status link assertion
		const piechartByJRStatusMock = CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA[2];
		const piechartByJRStatusModel = this.model.widgets.find(({ id }) => id === String(piechartByJRStatusMock.id));
		const piechartByJRStatusDOM = findWidget(WIDGET_TYPES.donutChart, piechartByJRStatusModel.name);

		piechartByJRStatusDOM.typeSpecificElements.chartItems.forEach((chartItem, index) => {
			// items with O count are not shown in the piechart
			assert.ok(chartItem.link.includes('/a/journeys/activities/view/all_activities'), `${chartItem.label} part has link to In Progress Activities list view`);

			const queryHash = JSON.parse(decodeURIComponent(chartItem.link.split('query_hash=')[1]))[0];
			const expectedQueryHash = {
				value: String(piechartByJRStatusMock.widget_data.chart_details[index].id),
				condition: 'journey_request_status',
				operator: 'is_in',
				type: "default",
				options: { column_name: 'journeyrequest.status' }
			};
			assert.deepEqual(queryHash, expectedQueryHash, `${chartItem.label} part has proper queryHash`);
		});

		// bar chart by Assigned to query assertion
		const barchartByAssignedToMock = CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA[3];
		const barchartByAssignedToModel = this.model.widgets.find(({ id }) => id === String(barchartByAssignedToMock.id));
		const barchartByAssignedToDOM = findWidget(WIDGET_TYPES.barChart, barchartByAssignedToModel.name);
		barchartByAssignedToDOM.typeSpecificElements.chartItems.forEach((chartItem, index) => {
			const assigneeId = String(barchartByAssignedToMock.widget_data.chart_details[index].id);
			const queryHash = JSON.parse(decodeURIComponent(chartItem.link.split('query_hash=')[1]))[0];
			const expectedQueryHash = {
				value: { id: assigneeId, value: chartItem.label },
				condition: 'assignee_id',
				operator: 'is_in',
				type: "default"
			};
			assert.deepEqual(queryHash, expectedQueryHash, `${chartItem.label} bar has proper queryHash`);
		});

		// pie chart by Assigned to query assertion
		const piechartByAssignedToMock = CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA[4];
		const piechartByAssignedToModel = this.model.widgets.find(({ id }) => id === String(piechartByAssignedToMock.id));
		const piechartByAssignedToDOM = findWidget(WIDGET_TYPES.donutChart, piechartByAssignedToModel.name);
		piechartByAssignedToDOM.typeSpecificElements.chartItems.forEach((chartItem, index) => {
			const assigneeId = String(piechartByAssignedToMock.widget_data.chart_details[index].id);
			const queryHash = JSON.parse(decodeURIComponent(chartItem.link.split('query_hash=')[1]))[0];
			const expectedQueryHash = {
				value: { id: assigneeId, value: chartItem.label },
				condition: 'assignee_id',
				operator: 'is_in',
				type: "default"
			};
			assert.deepEqual(queryHash, expectedQueryHash, `${chartItem.label} piechart has proper queryHash`);
		});
	});

	test('TC-61802950: Verify default widgets display on dashboard load', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['esm_jr_activity_dashboard']});

		this.server.get('/api/_/dashboards/default', (schema) => {
			const dashboard = schema.db.dashboardDetails.findBy({ is_shared: false });
			// default widgets and journey activities widgets when activity dashboard feature is enabled
			dashboard.widgets = [ ...dashboard.widgets, ...DEFAULT_JOURNEY_ACTIVITIES_WIDGETS];

			return {
				dashboard,
				meta: {},
				user: {
					id: schema.db.dashboards.find(dashboard.id).user_id,
					name: 'FD agent'
				},
			}
		});

		this.server.get('/api/_/dashboards/:id/widgets_data', () => ({
			widgets: [...WIDGET_DATA_FIXTURES.widgetRealData, ...DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA],
		}));
		
		await renderComponent.bind(this)({ dashboard_id: 'default' });

		const widgets = this.model.widgets;

		const journeyScorecard = findWidget(WIDGET_TYPES.scoreCard, widgets.find(({ id }) => id === String(DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA[0].id)).name);
		assert.ok(journeyScorecard, 'Journey Activities Scorecard is displayed in default dashboard');

		const journeyBarchart = findWidget(WIDGET_TYPES.barChart, widgets.find(({ id }) => id === String(DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA[1].id)).name);
		assert.ok(journeyBarchart, 'Journey Activities Barchart is displayed in default dashboard');

		const journeyPiechart = findWidget(WIDGET_TYPES.donutChart, widgets.find(({ id }) => id === String(DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA[2].id)).name);
		assert.ok(journeyPiechart, 'Journey Activities Piechart is displayed in default dashboard');
	});
})
