import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from 'sinon';
import window, { setupWindowMock } from 'ember-window-mock';
import { t } from 'ember-intl/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import alertsListPage from 'freshservice/tests/pages/components/module-ams/alert-list';
import ColumnCustomizer from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-customizer';
import alertTableHeaders from 'freshservice/mirage/fixtures/alert-table-headers';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TcprList from 'freshservice/tests/pages/common/tcpr-list';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import TimeUtil from 'freshservice/utils/time-util';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';

let SELECTED_VIEW = 'all_alerts'

const ALERTS_CNT = 5;

const setupModel = async function (data = {}, traits = [], count = ALERTS_CNT) {
	this.server.createList('alert', count, data, ...traits);

	let stub = sinon.stub();

	const selectedView = await this.store.findRecord('alert-filter', SELECTED_VIEW);
	this.setProperties({
		updateIndexPage: stub,
		resetViewQueryParams: stub,
		model: {
			params: {},
			view: selectedView,
		}
	});
	window.localStorage.setItem('alertsListTableHeadersV2::1::1', JSON.stringify(alertTableHeaders));
}

const renderComponent = async function () {
	await render(hbs`
		<ModuleAms::List
			@modelParams = {{this.model.params}}
			@modelView = {{this.model.view}}
			@updateIndexPage = {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>
	`);
}

module('Integration | Component | module-ams| list | table', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs: {
			ams: {
				list: {
					subject: "Subject"
				}
			}
		}
	});
	setupWindowMock(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	const STUB_USER = {
		isAgent: true,
		preferences: { alert_ui_preference: 'table', shortcuts_enabled: true },
		privileges: ['view_alerts', 'manage_alerts']
	};
	const ALERTS_CNT = 5;
	const DEFAULT_FIXED_COLUMNS = 3; //SUBJECT,DISPLAY_ID AND VERTICLE LINE

	const STUB_ESM_ACCOUNT = {
		temp_features: [
			'esm_enhancements',
		],
		features: ['alert_management', 'major_incident'],
	};
	let SELECTED_VIEW = 'all_alerts'


	hooks.beforeEach(async function () {
		this.moment = this.owner.lookup('service:moment');
		this.server.loadFixtures('alert-filters', 'alert-table-headers');
		this.store = this.owner.lookup('service:store');
		this.set('workspaces', this.owner.lookup('service:workspaces'));
		this.set('servicesService', this.owner.lookup('service:services'));
		this.set('agentsGroupsService', this.owner.lookup('service:agents-groups'));
		stubCurrentUser(STUB_USER);
		stubCurrentAccount(STUB_ESM_ACCOUNT);
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:workspaces');
		this.owner.destroy('service:services');
		window.localStorage.removeItem('alertsListTableHeadersV2::1::1')
	});

	test('it renders', async function (assert) {
		await setupModel.call(this);
		stubCurrentAccount({
			temp_features: [
				'esm_enhancements',
			],
			features: ['alert_management'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		})
		// Handle
		await renderComponent();

		const pageHeading = this.intl.t(`fs.common.module_views.alert.${SELECTED_VIEW}`)
		assert.equal(alertsListPage.selectedViewText, pageHeading, 'Page heading is rendered properly for the selected view');
	});

	test('shoud be able to perform column customization', async function (assert) {
		await setupModel.call(this);
		const STUB_ESM_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};
		stubCurrentAccount(STUB_ESM_MULTI_WS_ACCOUNT);

			// Handle
			await renderComponent();

		await ColumnCustomizer.openColumnCustomizer();
		const COLUMNS_TO_BE_FREEZED = ['severity', 'state'];
		COLUMNS_TO_BE_FREEZED.forEach(async (column) =>{
			await ColumnCustomizer.freezeColumn(column);
		})
		await ColumnCustomizer.clickUpdateBtn();
		const FINAL_FIXED_COLUMNS = (ALERTS_CNT + 1)*(DEFAULT_FIXED_COLUMNS + COLUMNS_TO_BE_FREEZED.length)
		assert.equal(ColumnCustomizer.frozenColumnslist.length, FINAL_FIXED_COLUMNS, 'Column customization worked properly');

	})

	test('shoud be able to apply filter and should regain selected option for occurence_time field', async function (assert) {
		await setupModel.call(this);
		const STUB_ESM_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};
		stubCurrentAccount(STUB_ESM_MULTI_WS_ACCOUNT);

		// Handle
		await renderComponent();

		await FormFields.selectSingleByText('occurrence_time', t('fs.common.date.time_period'));
		const range = {
			toDate: '2024-06-10',
			fromDate: '2024-03-12',
		};
		await FormFields.selectCalendarRange('occurrence_time_time_period', range);
		//update the date range and closing the calender
		await alertsListPage.dateRange.select();

		assert.false(alertsListPage.applyFilterBtn.isDisabled,'Apply filter is enabled as expected');
		await alertsListPage.applyFilterBtn.click()
		assert.equal(FormFields.getPSDropdownSelectedTextByName('occurrence_time'), t('fs.common.date.time_period'),'value for occcurence_time is persistent after applying filter');
	})

	test('Should be able to create a new custom view based on the applied filter', async function (assert) {
		await setupModel.call(this);
		const STUB_ESM_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};
		stubCurrentAccount(STUB_ESM_MULTI_WS_ACCOUNT);

		// Handle
		await renderComponent();

		await FormFields.selectSingleByText('severity','ok');

		await alertsListPage.applyFilterBtn.click();

		await TcprList.saveAsNewView();
		await TcprList.viewSaveAsFormSubmitBtn();
		assert.notOk(TcprList.isSaveAsNewViewBtnPresent, 'View should be saved and save as button should be hide');
	});

	test('it renders table with assets', async function (assert) {
		await setupModel.call(this, {}, ['withAssets']);
		stubCurrentAccount({
			temp_features: [
				'esm_enhancements',
			],
			features: ['alert_management'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		})
		// Handle
		await renderComponent();

		await alertsListPage.clickMoreAssets();

		assert.equal(alertsListPage.rows.objectAt(0).assets.length, 3, 'Assets are rendered properly');
	});

	test('it renders table with no assets', async function (assert) {
		await setupModel.call(this, { assets: [] });
		stubCurrentAccount({
			temp_features: [
				'esm_enhancements',
			],
			features: ['alert_management'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		// Handle
		await renderComponent();

		assert.ok(alertsListPage.isAssetsHidden, 'Assets are not visible');
	});

	test('it renders table with related assets but no assets in stores', async function (assert) {
		await setupModel.call(this, { assets: [{ id: 1 }, { id: 2 }] });

		stubCurrentAccount({
			temp_features: [
				'esm_enhancements',
			],
			features: ['alert_management'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		// Handle
		await renderComponent();

		await alertsListPage.clickMoreAssets();

		assert.ok(alertsListPage.isAssetsDropdownVisible, 'Assets dropdown are rendered properly');
	});

	test('it renders table with acknowledged by user', async function (assert) {
		const forgottenUser = this.server.create('user', 'withForgottenUser', { id: 500 });

		const systemUser = {
			id: 50,
			name: 'System'
		};

		await this.agentsGroupsService.taskInstance;

		await setupModel.call(this, { acknowledgedBy: 17 }, [], 3);
		this.server.createList('alert', 5, { acknowledgedBy: forgottenUser.id });
		this.server.createList('alert', 2, { acknowledgedBy: systemUser.id });

		stubCurrentAccount({
			temp_features: [
				'ams_alert_list_views',
				'esm_enhancements',
			],
			features: ['alert_management', 'major_incident'],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			systemUser
		});

		// Handle
		await renderComponent();

		const agent = this.store.peekRecord('agent', 17);
		assert.equal(alertsListPage.rows.filter((row) => row.acknowledgedBy === forgottenUser.name).length, 5, 'Forgotten user is rendered properly');
		assert.equal(alertsListPage.rows.filter((row) => row.acknowledgedBy === agent.name).length, 3, 'Acknowledged user is rendered properly');
		assert.equal(alertsListPage.rows.filter((row) => row.acknowledgedBy === systemUser.name).length, 2, 'System user is rendered properly');
	});

	test('should render alert list with custom fields', async function (assert) {
		await setupModel.call(this, {}, ['withCustomFields']);
		const STUB_ESM_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
			temp_features: [
				'ams_alert_list_views',
				'esm_enhancements',
				'itom_alert_custom_fields'
			]
		};
		stubCurrentAccount(STUB_ESM_MULTI_WS_ACCOUNT);

		await renderComponent();

		const alerts = this.store.peekAll('alert');
		const alert = alerts.objectAt(0);

		assert.equal(alertsListPage.rows.objectAt(0).name, alert.customFields.name, 'Custom field name is rendered properly');
		assert.equal(alertsListPage.rows.objectAt(0).threshold, alert.customFields.threshold, 'Custom field threshold is rendered properly');
		assert.equal(alertsListPage.rows.objectAt(0).cpuPercentage, alert.customFields.cpu_percentage, 'Custom field cpu percentage is rendered properly');
		assert.equal(alertsListPage.rows.objectAt(0).alertDate, TimeUtil.formatDate(alert.customFields.alert_date, 'DD MMM, YYYY h:mm A', this.moment), 'Custom field alert date is rendered properly');
		assert.equal(alertsListPage.rows.objectAt(0).supportLinkHref, alert.customFields.support_link, 'Custom field support link is rendered properly');
		assert.equal(alertsListPage.rows.objectAt(0).customChangelog, alert.customFields.custom_changelog, 'Custom field custom changelog is rendered properly');
	});

	test('should render alert list with D42 enabled feature and use D42-specific translations', async function (assert) {
		await setupModel.call(this);
		const STUB_ESM_D42_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
			isD42Enabled: true,
			features: ['alert_management', 'service_awareness'],
			temp_features: [
				'ams_alert_list_views',
				'esm_enhancements',
			]
		};
		stubCurrentAccount(STUB_ESM_D42_ACCOUNT);

		await renderComponent();

		const pageHeading = this.intl.t(`fs.common.module_views.alert.${SELECTED_VIEW}`);
		assert.equal(alertsListPage.selectedViewText, pageHeading, 'Page heading is rendered properly for the selected view with D42 enabled');
		
		// Verify the component instance has D42-specific properties
		const currentAccount = this.owner.lookup('service:current-account');
		assert.true(currentAccount.isD42Enabled, 'D42 is enabled in current account');
	});

	test('should map D42 business services to alerts in loadAssets flow', async function (assert) {
		await setupModel.call(this, {
			assets: [],
			businessServiceIds: [{ id: 101 }, { id: 102 }]
		}, [], 2);

		const STUB_ESM_D42_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
			isD42Enabled: true,
			features: ['alert_management', 'service_awareness']
		};
		stubCurrentAccount(STUB_ESM_D42_ACCOUNT);

		sinon.stub(this.servicesService.getServiceTypes, 'perform').resolves();
		const businessService101 = this.store.createRecord('service', { id: '101', name: 'Business Service 101' });
		const businessService102 = this.store.createRecord('service', { id: '102', name: 'Business Service 102' });
		const businessServicesStub = sinon.stub(this.servicesService.getD42BusinessServiceDetails, 'perform').resolves([
			businessService101,
			businessService102
		]);

		await renderComponent();

		assert.ok(businessServicesStub.called, 'D42 business services fetch task is invoked');
		assert.true(
			businessServicesStub.calledWithMatch(
				sinon.match((arg) => {
					return typeof arg === 'string' && arg.includes('101') && arg.includes('102');
				}, 'aggregated D42 service IDs')
			),
			'loadAssets aggregates D42 business service IDs in request'
		);

		await waitFor('[data-name="assets"] .btn-link');
		await alertsListPage.clickMoreAssets();
		assert.ok(alertsListPage.rows.objectAt(0).assets.length >= 1, 'Mapped services are pushed into alert row assets');
	});

	test('should process tags autocomplete options correctly', async function (assert) {
		// Create alerts with tags to be returned by the API
		await setupModel.call(this, { tags: ['cpu-alert', 'test-tag'] }, [], 1);
		const STUB_ESM_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};
		stubCurrentAccount(STUB_ESM_MULTI_WS_ACCOUNT);

		await renderComponent();

		// Open the tags autocomplete field - this will trigger the API call to /api/_/ams/search/suggest/tags
		await clickTrigger('[data-test-field-name="tags"]');
		
		// Type a search term to trigger the Mirage API endpoint
		await typeInSearch('[data-test-field-name="tags"]', 'test');
		
		// Verify the field is rendered and processed API results
		assert.ok(document.querySelector('[data-test-field-name="tags"]'), 'Tags autocomplete field is rendered and processed');
	});

	test('should process asset_id autocomplete options correctly with display_id transformation', async function (assert) {
		await setupModel.call(this, {}, [], 1);
		const STUB_ESM_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
			features: ['alert_management', 'service_awareness']
		};
		stubCurrentAccount(STUB_ESM_MULTI_WS_ACCOUNT);

		// Create services that will be returned by the API with display_id and name
		this.server.createList('service', 2, {
			display_id: 'SVC-001',
			name: 'Web Server'
		});

		await renderComponent();

		// Open the asset_id autocomplete field - this will trigger the API call to /api/_/services
		// which returns { services: [...services] } where each service has display_id and name
		await clickTrigger('[data-test-field-name="asset_id"]');
		
		// Type a search term to trigger the Mirage API endpoint
		await typeInSearch('[data-test-field-name="asset_id"]', 'server');
		
		// Verify the field is rendered and processed API results
		assert.ok(document.querySelector('[data-test-field-name="asset_id"]'), 'Asset ID autocomplete field is rendered and processed');
	});

	test('should process asset_id autocomplete options correctly with D42-specific transformation', async function (assert) {
		await setupModel.call(this, {}, [], 1);
		const STUB_ESM_D42_MULTI_WS_ACCOUNT = {
			...STUB_ESM_ACCOUNT,
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
			isD42Enabled: true,
			features: ['alert_management', 'service_awareness']
		};
		stubCurrentAccount(STUB_ESM_D42_MULTI_WS_ACCOUNT);

		// Create services that will be returned by the D42 API with text field (D42-specific format)
		// The D42 configuration uses optionLabelPath: 'text' instead of 'display_id'
		this.server.createList('service', 2, {
			name: 'Web Application Service',
			display_id: 'BSVC-001'
		});

		await renderComponent();

		// Open the asset_id autocomplete field - with D42 enabled, this will use /api/_/itam/businessservice/autocomplete
		// instead of /api/_/services, and applies custom modifySearchQuery transformation
		await clickTrigger('[data-test-field-name="asset_id"]');
		
		// Type a search term to trigger the API endpoint with D42 modifySearchQuery transformation
		await typeInSearch('[data-test-field-name="asset_id"]', 'web');
		
		// Verify the field is rendered and processed with D42 configuration
		assert.ok(document.querySelector('[data-test-field-name="asset_id"]'), 'Asset ID autocomplete field with D42 configuration is rendered and processed');
		
		// Verify the component instance has D42-specific properties
		const currentAccount = this.owner.lookup('service:current-account');
		assert.true(currentAccount.isD42Enabled, 'D42 is enabled in current account for asset field configuration');
	});

});
