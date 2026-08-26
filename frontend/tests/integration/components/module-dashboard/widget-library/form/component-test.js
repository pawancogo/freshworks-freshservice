import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { clickTrigger } from 'ember-power-select/test-support/helpers';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { MODULE_TYPE_DATA, MODULE_TYPES } from 'freshservice/constants/dashboard/widget-library';
import WIDGET_DATA_FIXTURES from 'freshservice/mirage/fixtures/dashboard/widget-data';
import WIDGET_DATA_JOURNEYS_FIXTURES from 'freshservice/mirage/fixtures/dashboard/widget-data-journeys';
import WORKSPACE_LIST_FIXTURES from 'freshservice/mirage/fixtures/workspaces/list';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import WidgetCustomizationPage from 'freshservice/tests/pages/components/module-dashboard/widget-customization';

const TEST_ACCOUNT = {
	subscription: {
		subscription_plan: 'Enterprise',
	},
	features: ['gamification', 'gamification_enable', 'freshvisuals', 'round_robin', 'itil_modules'],
	isSingleWsMode: true,
	isMultiWorkspaceMode: false
};

const TEST_ACCOUNT_MULTI_WS = {
	...TEST_ACCOUNT,
	isSingleWsMode: false,
	isMultiWorkspaceMode: true
};

const TEST_USER = {
	privileges: ['manage_agent_availability'],
	userData: {
		scopes: ['all_tickets', 'all_tasks', 'all_problems', 'all_changes', 'all_releases'],
		privileged_workspaces: {
			manage_agent_availability: [8, 11, 9, 12, 2],
			manage_agents: [8, 11, 9, 12, 2],
		},
		privileges: ['view_all_onboarding_requests', 'view_all_offboarding_requests', 'view_journey_requests']
	}
};

function createWidget(store, server, ...traits) {
	// Create widget using factory with specified traits
	const widgetData = server.create('widget', ...traits);
	
	const widget = store.createRecord('widget', {
		type: widgetData.type,
		name: widgetData.name,
		moduleType: widgetData.moduleType,
		width: widgetData.width,
		height: widgetData.height,
		x: widgetData.x,
		y: widgetData.y,
	});
	
	// Create fragment from factory data - Ember Data requires explicit fragment creation
	const fragmentPath = `fragments/widget-config/${widgetData.configData.$type}`;
	const configData = store.createFragment(fragmentPath, widgetData.configData);
	widget.set('configData', configData);

	return widget;
}

async function renderComponent() {
	await render(hbs `
		<ModuleDashboard::WidgetLibrary::Form 
      @dashboard={{this.dashboard}}
      @widgets={{this.widgets}}
      @backWidgets={{this.backWidgets}}
      @isWidgetInValid={{this.isWidgetInValid}}
      @selectedWidget={{this.selectedWidget}}
      @isDefaultDashboard={{this.isDefaultDashboard}}
      @showErrorMessage={{this.showErrorMessage}}
    />
	`);
}

module('Integration | Component | module-dashboard | widget-library | form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		// Mock workspaces API
		this.server.get('/api/_/workspaces', () => ({
			workspaces: WORKSPACE_LIST_FIXTURES.workspaces
				.filter(({ id }) => [8, 9].includes(id))
				.map((workspace) => ({ ...workspace, agent_ids: [1] })),
		}));

		// Load workspaces into the store
		await this.store.findAll('workspace');

		// Mock widget data preview API - returns data based on query params (type and module_type)
		this.server.get('/api/_/dashboards/default/widget_data_preview', (schema, request) => {
			const widgetType = request.queryParams.type;
			const moduleType = request.queryParams.module_type;

			if(moduleType === MODULE_TYPES.journeys) {
				return WIDGET_DATA_JOURNEYS_FIXTURES.widgetFormData[widgetType];
			}

			return WIDGET_DATA_FIXTURES.widgetFormData[widgetType];
		});

		// Create dashboard
		const dashboard = this.store.createRecord('dashboard', {
			name: 'Test Dashboard',
		});

		setProperties(this, {
			dashboard: dashboard,
			widgets: [],
			isWidgetInValid: false,
			isDefaultDashboard: true,
			backWidgets: () => {},
			showErrorMessage: () => {},
		});
	});

	test('it renders the form with the scorecard widget fields for single workspace mode', async function (assert) {
		this.selectedWidget = createWidget(this.store, this.server, 'asScorecard');

		await renderComponent();
		await settled();

		// Assert if the form is rendered with the scorecard widget fields
		assert.ok(WidgetCustomizationPage.widgetForm.isModuleTypeFieldVisible, 'Module type field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isFilterIdFieldVisible, 'Filter ID field should be visible');
		assert.notOk(WidgetCustomizationPage.widgetForm.isWidgetCategoryFieldVisible, 'Widget category field should not be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isWidgetLabelFieldVisible, 'Widget label field should be visible');

		// Module type field should be visible with valid options
		const { options: moduleTypeOptions } = await FormFields.getDataForField('moduleType', true);
		const expectedModuleTypeOptions = MODULE_TYPE_DATA.filter(({ id }) => ['1', '5', '2', '3', '4', '7', '8', '9'].includes(id))
			.map(({ name }) => name);
		assert.deepEqual(moduleTypeOptions, expectedModuleTypeOptions, 'Module type options include necessary modules');

		// Filter ID field should be visible with valid options
		const { options: filterOptions } = await FormFields.getDataForField('configData.filterId', true);
		const EXPECTED_FILTER_OPTIONS = WIDGET_DATA_FIXTURES.widgetFormData.scorecard.filters.map(({ name }) => name);
		assert.deepEqual(filterOptions, EXPECTED_FILTER_OPTIONS, 'Filter ID options should match');

		const filterName = WIDGET_DATA_FIXTURES.widgetFormData.scorecard.filters[0].name;
		const label = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(label, filterName, 'Widget label contains filter name in initial state');

		await clickTrigger('[data-test-field-name="configData.filterId"]');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group').doesNotExist('Workspace group is not available');

		// After selecting a different filter, the label should be updated with the filter name
		await FormFields.selectSingle('configData.filterId', 1);

		const secondFilterName = WIDGET_DATA_FIXTURES.widgetFormData.scorecard.filters[1].name;
		const labelAfterSecondFilterSelection = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(labelAfterSecondFilterSelection, secondFilterName, 'Widget label should be updated when a different filter is selected');
	});

	test('it renders the form with the scorecard widget fields for multi workspace mode', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_MULTI_WS);
		this.selectedWidget = createWidget(this.store, this.server, 'asScorecard');

		await renderComponent();
		await settled();

		await clickTrigger('[data-test-field-name="configData.filterId"]');

		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ws-name').containsText(this.intl.t('fs.common.all_workspaces'), 'All workspaces group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ws-name').containsText('HR Admin', 'Workspace group should be visible');

		await FormFields.selectSingle('configData.filterId', 1);

		const expectedLabel = WIDGET_DATA_FIXTURES.widgetFormData.scorecard.filters[1].name;
		const label = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(label, expectedLabel, 'Widget label should be updated when a filter is selected');
	});

	test('it renders the form with the barchart widget fields for single workspace mode', async function (assert) {
		this.selectedWidget = createWidget(this.store, this.server, 'asBarchart');

		await renderComponent();
		await settled();

		// Assert if the form is rendered with the barchart widget fields
		assert.ok(WidgetCustomizationPage.widgetForm.isModuleTypeFieldVisible, 'Module type field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isFilterIdFieldVisible, 'Filter ID field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isWidgetCategoryFieldVisible, 'Widget category field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isWidgetLabelFieldVisible, 'Widget label field should be visible');

		// Module type field should be visible with valid options
		const { options: moduleTypeOptions } = await FormFields.getDataForField('moduleType', true);
		const expectedModuleTypeOptions = MODULE_TYPE_DATA.filter(({ id }) => ['1', '2', '3', '4', '7', '8', '9'].includes(id))
			.map(({ name }) => name);
		assert.deepEqual(moduleTypeOptions, expectedModuleTypeOptions, 'Module type options include necessary modules');

		// Filter ID field should be visible with valid options
		const { options: filterOptions } = await FormFields.getDataForField('configData.filterId', true);
		const EXPECTED_FILTER_OPTIONS = WIDGET_DATA_FIXTURES.widgetFormData.barchart.filters.map(({ name }) => name);
		assert.deepEqual(filterOptions, EXPECTED_FILTER_OPTIONS, 'Filter ID options should match');

		// Widget category field should be visible with valid options
		const { options: categoryOptions } = await FormFields.getDataForField('configData.category', true);
		const EXPECTED_CATEGORY_OPTIONS = WIDGET_DATA_FIXTURES.widgetFormData.barchart.category.map(({ name }) => name);
		assert.deepEqual(categoryOptions, EXPECTED_CATEGORY_OPTIONS, 'Category options should match');

		const expectedLabel = `${WIDGET_DATA_FIXTURES.widgetFormData.barchart.filters[0].name} ${this.intl.t('fs.common.by')} ${WIDGET_DATA_FIXTURES.widgetFormData.barchart.category[0].name}`;
		const label = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(label, expectedLabel, 'Widget label contains filter name and category in initial state');

		await clickTrigger('[data-test-field-name="configData.filterId"]');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group').doesNotExist('Workspace group is not available');

		// After selecting a different filter and category, the label should be updated with the filter name and category
		await FormFields.selectSingle('configData.filterId', 1);
		await FormFields.selectSingle('configData.category', 1);

		const expectedLabelAfterChange = `${WIDGET_DATA_FIXTURES.widgetFormData.barchart.filters[1].name} ${this.intl.t('fs.common.by')} ${WIDGET_DATA_FIXTURES.widgetFormData.barchart.category[1].name}`;
		const labelAfterChange = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(labelAfterChange, expectedLabelAfterChange, 'Widget label should be updated when a different filter and category is selected');
	});

	test('it renders the form with the barchart widget fields for multi workspace mode', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_MULTI_WS);
		this.selectedWidget = createWidget(this.store, this.server, 'asBarchart');

		await renderComponent();
		await settled();
		
		await clickTrigger('[data-test-field-name="configData.filterId"]');

		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ws-name').containsText(this.intl.t('fs.common.all_workspaces'), 'All workspaces group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ws-name').containsText('HR Admin', 'Workspace group should be visible');

		await FormFields.selectSingle('configData.filterId', 1);

		const expectedLabel = `${WIDGET_DATA_FIXTURES.widgetFormData.barchart.filters[1].name} ${this.intl.t('fs.common.by')} ${WIDGET_DATA_FIXTURES.widgetFormData.barchart.category[0].name}`;
		const label = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(label, expectedLabel, 'Widget label should be updated when a filter is selected');
	});

	test('it renders the form with the piechart widget fields for single workspace mode', async function (assert) {
		this.selectedWidget = createWidget(this.store, this.server, 'asPiechart');

		await renderComponent();
		await settled();

		// Assert if the form is rendered with the piechart widget fields
		assert.ok(WidgetCustomizationPage.widgetForm.isModuleTypeFieldVisible, 'Module type field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isFilterIdFieldVisible, 'Filter ID field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isWidgetCategoryFieldVisible, 'Widget category field should be visible');
		assert.ok(WidgetCustomizationPage.widgetForm.isWidgetLabelFieldVisible, 'Widget label field should be visible');

		// Module type field should be visible with valid options
		const { options: moduleTypeOptions } = await FormFields.getDataForField('moduleType', true);
		const expectedModuleTypeOptions = MODULE_TYPE_DATA.filter(({ id }) => ['1', '2', '3', '4', '7', '8', '9'].includes(id))
			.map(({ name }) => name);
		assert.deepEqual(moduleTypeOptions, expectedModuleTypeOptions, 'Module type options include necessary modules');

		// Filter ID field should be visible with valid options
		const { options: filterOptions } = await FormFields.getDataForField('configData.filterId', true);
		const EXPECTED_FILTER_OPTIONS = WIDGET_DATA_FIXTURES.widgetFormData.piechart.filters.map(({ name }) => name);
		assert.deepEqual(filterOptions, EXPECTED_FILTER_OPTIONS, 'Filter ID options should match');

		// Widget category field should be visible with valid options
		const { options: categoryOptions } = await FormFields.getDataForField('configData.category', true);
		const EXPECTED_CATEGORY_OPTIONS = WIDGET_DATA_FIXTURES.widgetFormData.piechart.category.map(({ name }) => name);
		assert.deepEqual(categoryOptions, EXPECTED_CATEGORY_OPTIONS, 'Category options should match');

		const expectedLabel = `${WIDGET_DATA_FIXTURES.widgetFormData.piechart.filters[0].name} ${this.intl.t('fs.common.by')} ${WIDGET_DATA_FIXTURES.widgetFormData.piechart.category[0].name}`;
		const label = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(label, expectedLabel, 'Widget label contains filter name and category in initial state');

		await clickTrigger('[data-test-field-name="configData.filterId"]');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group').doesNotExist('Workspace group is not available');

		// After selecting a different filter and category, the label should be updated with the filter name and category
		await FormFields.selectSingle('configData.filterId', 1);
		await FormFields.selectSingle('configData.category', 1);

		const expectedLabelAfterChange = `${WIDGET_DATA_FIXTURES.widgetFormData.piechart.filters[1].name} ${this.intl.t('fs.common.by')} ${WIDGET_DATA_FIXTURES.widgetFormData.piechart.category[1].name}`;
		const labelAfterChange = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(labelAfterChange, expectedLabelAfterChange, 'Widget label should be updated when a different filter and category is selected');
	});

	test('it renders the form with the piechart widget fields for multi workspace mode', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_MULTI_WS);
		this.selectedWidget = createWidget(this.store, this.server, 'asPiechart');

		await renderComponent();
		await settled();
		
		await clickTrigger('[data-test-field-name="configData.filterId"]');

		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ws-name').containsText(this.intl.t('fs.common.all_workspaces'), 'All workspaces group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ws-name').containsText('HR Admin', 'Workspace group should be visible');

		await FormFields.selectSingle('configData.filterId', 1);

		const expectedLabel = `${WIDGET_DATA_FIXTURES.widgetFormData.piechart.filters[1].name} ${this.intl.t('fs.common.by')} ${WIDGET_DATA_FIXTURES.widgetFormData.piechart.category[0].name}`;
		const label = WidgetCustomizationPage.widgetForm.widgetLabelFieldValue;
		assert.equal(label, expectedLabel, 'Widget label should be updated when a filter is selected');
	});

	test('it renders the form with the scorecard widget fields for single/multi workspace mode with journeys module', async function (assert) {
		this.selectedWidget = createWidget(this.store, this.server, 'asScorecard');

		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['esm_jr_activity_dashboard']
		});

		await renderComponent();
		await settled();

		// select journeys module type
		await FormFields.selectSingleByText('moduleType', MODULE_TYPE_DATA.find(({ id }) => id === MODULE_TYPES.journeys).name);
		await settled();

		await clickTrigger('[data-test-field-name="configData.filterId"]');

		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group .ws-name').doesNotExist('Workspace group is not available');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ember-power-select-group-name').containsText(this.intl.t('fs.modules.Journey-requests'), 'Journey requests group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ember-power-select-option').exists({count: 7}, 'Journey requests filters are available under Journey requests group');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ember-power-select-group-name').containsText(this.intl.t('fs.modules.Journey-request-activities'), 'Journey activities group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ember-power-select-option').exists({count: 5}, 'Journey activities filters are available under Journey activities group');

		await FormFields.selectSingle('configData.filterId', 1);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be null for journey requests filter');

		await FormFields.selectSingle('configData.filterId', 7);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), 'Journeys::JourneyRequestActivity', 'Sub module type should have expected value for journey activities filter');

		// select tickets module type
		await FormFields.selectSingleByText('moduleType', MODULE_TYPE_DATA.find(({ id }) => id === MODULE_TYPES.tickets).name);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be null for tickets module');

	});

	test('it renders the form with the barchart widget fields for single/multi workspace mode with journeys module', async function (assert) {
		this.selectedWidget = createWidget(this.store, this.server, 'asBarchart');

		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['esm_jr_activity_dashboard']
		});
		
		await renderComponent();
		await settled();

		// select journeys module type
		await FormFields.selectSingleByText('moduleType', MODULE_TYPE_DATA.find(({ id }) => id === MODULE_TYPES.journeys).name);
		await settled();

		await clickTrigger('[data-test-field-name="configData.filterId"]');
		
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group .ws-name').doesNotExist('Workspace group is not available');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ember-power-select-group-name').containsText(this.intl.t('fs.modules.Journey-requests'), 'Journey requests group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ember-power-select-option').exists({count: 7}, 'Journey requests filters are available under Journey requests group');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ember-power-select-group-name').containsText(this.intl.t('fs.modules.Journey-request-activities'), 'Journey activities group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ember-power-select-option').exists({count: 5}, 'Journey activities filters are available under Journey activities group');

		await FormFields.selectSingle('configData.filterId', 1);

		const { options: categoryOptions } = await FormFields.getDataForField('configData.category', true);
		const expectedCategoryOptions = WIDGET_DATA_JOURNEYS_FIXTURES.widgetFormData.barchart.category.filter(({ type }) => !type).map(({ name }) => name);
		assert.deepEqual(categoryOptions, expectedCategoryOptions, 'Category options for Journey requests filters should match');

		await FormFields.selectSingle('configData.category', 1);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be null for journey requests filter');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be null for journey requests filter');

		await FormFields.selectSingle('configData.filterId', 7);

		const { options: categoryOptionsForActivities } = await FormFields.getDataForField('configData.category', true);
		const expectedCategoryOptionsForActivities = WIDGET_DATA_JOURNEYS_FIXTURES.widgetFormData.barchart.category.filter(({ type }) => type === 'Journeys::JourneyRequestActivity').map(({ name }) => name);
		assert.deepEqual(categoryOptionsForActivities, expectedCategoryOptionsForActivities, 'Category options for Journey activities filters should match');
		assert.equal(this.selectedWidget.get('configData.subModuleType'), 'Journeys::JourneyRequestActivity', 'Sub module type should have expected value for journey activities filter');

		await FormFields.selectSingleByText('configData.category', 'Activity Status');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be null for Activity Status category');

		await FormFields.selectSingleByText('configData.category', 'Journey Request Status');
		assert.equal(this.selectedWidget.get('configData.options.column_name'), 'journeyrequest.status', 'Options should have respective column name for Journey Request Status category');

		await FormFields.selectSingleByText('configData.category', 'Activity Type');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be reset to null when category is changed');

		await FormFields.selectSingleByText('configData.category', 'Journey type');
		assert.equal(this.selectedWidget.get('configData.options.column_name'), 'journeyrequest.type', 'Options should have respective column name for Journey type category');

		await FormFields.selectSingle('configData.filterId', 1);
		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be reset to null when journey requests filter is selected');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be reset to null when journey request filter is selected');

		// select tickets module type
		await FormFields.selectSingleByText('moduleType', MODULE_TYPE_DATA.find(({ id }) => id === MODULE_TYPES.tickets).name);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be null for tickets module');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be null for tickets module');
	});

	test('it renders the form with the piechart widget fields for single/multi workspace mode with journeys module', async function (assert) {
		this.selectedWidget = createWidget(this.store, this.server, 'asPiechart');

		stubCurrentAccount({
			...TEST_ACCOUNT_MULTI_WS,
			temp_features: ['esm_jr_activity_dashboard']
		});
		
		await renderComponent();
		await settled();

		// select journeys module type
		await FormFields.selectSingleByText('moduleType', MODULE_TYPE_DATA.find(({ id }) => id === MODULE_TYPES.journeys).name);
		await settled();

		await clickTrigger('[data-test-field-name="configData.filterId"]');
		
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group .ws-name').doesNotExist('Workspace group is not available');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ember-power-select-group-name').containsText(this.intl.t('fs.modules.Journey-requests'), 'Journey requests group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(1) .ember-power-select-option').exists({count: 7}, 'Journey requests filters are available under Journey requests group');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ember-power-select-group-name').containsText(this.intl.t('fs.modules.Journey-request-activities'), 'Journey activities group should be visible');
		assert.dom('[data-test-field-name="configData.filterId"] .ember-power-select-group:nth-child(2) .ember-power-select-option').exists({count: 5}, 'Journey activities filters are available under Journey activities group');

		await FormFields.selectSingle('configData.filterId', 1);

		const { options: categoryOptions } = await FormFields.getDataForField('configData.category', true);
		const expectedCategoryOptions = WIDGET_DATA_JOURNEYS_FIXTURES.widgetFormData.piechart.category.filter(({ type }) => !type).map(({ name }) => name);
		assert.deepEqual(categoryOptions, expectedCategoryOptions, 'Category options for Journey requests filters should match');

		await FormFields.selectSingle('configData.category', 1);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be null for journey requests filter');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be null for journey requests filter');

		await FormFields.selectSingle('configData.filterId', 7);

		const { options: categoryOptionsForActivities } = await FormFields.getDataForField('configData.category', true);
		const expectedCategoryOptionsForActivities = WIDGET_DATA_JOURNEYS_FIXTURES.widgetFormData.piechart.category.filter(({ type }) => type === 'Journeys::JourneyRequestActivity').map(({ name }) => name);
		assert.deepEqual(categoryOptionsForActivities, expectedCategoryOptionsForActivities, 'Category options for Journey activities filters should match');
		assert.equal(this.selectedWidget.get('configData.subModuleType'), 'Journeys::JourneyRequestActivity', 'Sub module type should have expected value for journey activities filter');

		await FormFields.selectSingleByText('configData.category', 'Activity Status');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be null for Activity Status category');

		await FormFields.selectSingleByText('configData.category', 'Journey Request Status');
		assert.equal(this.selectedWidget.get('configData.options.column_name'), 'journeyrequest.status', 'Options should have respective column name for Journey Request Status category');

		await FormFields.selectSingleByText('configData.category', 'Activity Type');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be reset to null when category is changed');

		await FormFields.selectSingleByText('configData.category', 'Journey type');
		assert.equal(this.selectedWidget.get('configData.options.column_name'), 'journeyrequest.type', 'Options should have respective column name for Journey type category');

		await FormFields.selectSingle('configData.filterId', 1);
		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be reset to null when journey requests filter is selected');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be reset to null when journey request filter is selected');

		// select tickets module type
		await FormFields.selectSingleByText('moduleType', MODULE_TYPE_DATA.find(({ id }) => id === MODULE_TYPES.tickets).name);

		assert.equal(this.selectedWidget.get('configData.subModuleType'), null, 'Sub module type should be null for tickets module');
		assert.equal(this.selectedWidget.get('configData.options'), null, 'Options should be null for tickets module');
	});

	test('TC-61802951: Verify default views are visible under Jounreys in Score card, Bar chart, Donut chart', async function (assert) {

		const { JOURNEY_REQUEST_FILTERS, JOURNEY_REQUEST_ACTIVITY_FILTERS } = WIDGET_DATA_JOURNEYS_FIXTURES;
		const allDefaultFilters = [...JOURNEY_REQUEST_FILTERS, ...JOURNEY_REQUEST_ACTIVITY_FILTERS].filter(filter => filter.default).map(filter => filter.name);

		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['esm_jr_activity_dashboard']
		});

		assert.expect(3 * allDefaultFilters.length, 'Scorecard, Barchart, Donut chart widgets should contain default views');

		this.selectedWidget = createWidget(this.store, this.server, 'asScorecard', 'forJourneys');
		await renderComponent();
		await settled();

		const { options: scorecardFilterOptions } = await FormFields.getDataForField('configData.filterId', true);

		allDefaultFilters.forEach(defaultFilterName => {
			assert.ok(
				scorecardFilterOptions.includes(defaultFilterName),
				`Scorecard Filter options should contain default view: ${defaultFilterName}`
			);
		});

		this.selectedWidget = createWidget(this.store, this.server, 'asBarchart', 'forJourneys');
		await renderComponent();
		await settled();

		const { options: barchartFilterOptions } = await FormFields.getDataForField('configData.filterId', true);

		allDefaultFilters.forEach(defaultFilterName => {
			assert.ok(
				barchartFilterOptions.includes(defaultFilterName),
				`Barchart Filter options should contain default view: ${defaultFilterName}`
			);
		});

		this.selectedWidget = createWidget(this.store, this.server, 'asPiechart', 'forJourneys');
		await renderComponent();
		await settled();

		const { options: piechartFilterOptions } = await FormFields.getDataForField('configData.filterId', true);

		allDefaultFilters.forEach(defaultFilterName => {
			assert.ok(
				piechartFilterOptions.includes(defaultFilterName),
				`Piechart Filter options should contain default view: ${defaultFilterName}`
			);
		});
	});
});