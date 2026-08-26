import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupMirage } from 'ember-cli-mirage/test-support';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { selectChoose } from 'ember-power-select/test-support';
import serviceList, { headerPageTitleContainer, deleteConfirmModal, enableServiceTypeModal } from 'freshservice/tests/pages/components/module-ams/services/list';
import { serviceCreateForm, serviceCreateFooter } from 'freshservice/tests/pages/components/module-ams/services/create/form';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import TimeUtil from 'freshservice/utils/time-util';
import { set } from "@ember/object";
import workspace from "freshservice/utils/workspace";
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import SERVICE_TYPES from 'freshservice/mirage/fixtures/asset-type-services';

const TEST_USER = {
	privileges: ['manage_ci', 'delete_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['delete_ci', 'manage_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'all',
};

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

const MULTI_WS_ACCOUNT = {
	...TEST_ACCOUNT,
	temp_features: [],
	hasWorkspaceFeature: () => false,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

const setUpUsersForMultiWorkspace = (user = {}, account = {}) => {
	stubCurrentUser({
		...TEST_USER,
		userData: {
			privileged_workspaces: {
				manage_ci: [8, 11, 9, 12, 23]
			}
		},
		...user
	});
	stubCurrentAccount({ ...MULTI_WS_ACCOUNT, ...account });
};

function errorResponse() {
	return new Response(400, {}, { errors: [{ detail: { code: 'invalid_value', field: 'body' } }] })
}


async function setUpCurrentView(viewType = 'all', modelParams = {}) {
	const defaultFilterView = await this.store.peekRecord('services-filter', viewType);
	let stub = sinon.stub();

	this.setProperties({
		model: {
			view: defaultFilterView,
			params: {
				...DEFAULT_PARAMS,
				...modelParams,
				view: viewType
			}
		},
		updateIndexPage: stub,
		resetViewQueryParams: stub
	});

	window.sessionStorage.setItem('storage:sessions/services',
		JSON.stringify({ servicesListSelectedView: JSON.stringify({ view: viewType }) }));
}

async function renderComponent() {
	await render(hbs`
		<div id="header-page-title-container"></div>
		<ModuleAms::Services::List
			@modelParams = {{this.model.params}}
			@updateIndexPage = {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
			@modelView={{this.model.view}}
		/>`);
}

module('Integration | Component | module-ams/services/list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks,  {
		fs: {
			common: {
				"paginate_x-y_of_z": "{start} - {end} of {total}",
				yes: 'Yes'
			},
			services: {
				status: {
					operational: 'Operational',
					needs_attention: 'Needs Attention'
				},
				list: {
					status: 'Health status',
					empty: {
						no_result: 'No results found',
						change_search_keywords: 'Modify the <b {attr1}>search keywords</b>',
						reset_filter: '<b {attr1}>Reset the filter</b>'
					}
				}
			}
		}
	});
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.server.loadFixtures('workspaces', 'asset-types', 'asset-type-fields');
		this.server.avoidUsingFixturesInAssetTypeFields = true;

		this.store = this.owner.lookup('service:store');
		await setUpCurrentView.call(this);

		this.servicesServices = this.owner.lookup('service:services');
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');

		clearStorages();
	});

	test('it should render the table', async function (assert) {
		this.server.loadFixtures('services');

		await renderComponent();

		assert.equal(serviceList.table.rows.length, 2, 'Has same number of rows as items available in the model');
		assert.notOk(serviceList.table.options.selectAll.isVisible, 'Select All Checkboxes are not visible');
	});

	test('it should sort the table', async function (assert) {
		this.server.loadFixtures('services');

		// ARRANGE
		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });

		// ACT
		await renderComponent();
		await serviceList.table.header.items.objectAt(0).click(); // Click Service Name column header

		// ASSERT
		assert.ok(updateIndexPageStub.calledWithMatch({ order_by: 'name', order_type: 'desc' }, {}), 'Call updateIndexPage with correct order params');
	});

	test('it should render page with pagination', async function (assert) {
		// ARRANGE
		this.server.createList('service', 100, { workspace_id: 1, asset_type_id: 11 });
		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });

		// ACT
		await renderComponent();

		// ASSERT
		assert.equal(serviceList.table.rows.length, 30, 'Total number of records should be 30');
		await serviceList.pagination.top.next.click();
		assert.ok(updateIndexPageStub.calledWithMatch({ page: 2 }, {}), 'Called with next page number');
	});

	test('it should search the table', async function (assert) {
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this);

		await renderComponent();
		await serviceList.search.input.focus();
		await serviceList.search.input.enter();
		await serviceList.search.input.fillIn('Service 2');
		await serviceList.search.input.enter();

		assert.notOk(serviceList.filter.toggle.isVisible, 'Filter icon is not visible');
		assert.equal(serviceList.table.rows.length, 1, 'Total number of rows is 1');
		assert.equal(serviceList.table.rows.objectAt(0).data.objectAt(0).text, 'Service 2', 'Fist item should be the match'); // First cell in first row
		await settled();
		await serviceList.search.clear.click();
		assert.equal(serviceList.table.rows.length, 2, 'Total number of rows is 2 after clearing search');
		assert.equal(serviceList.table.rows.objectAt(0).data.objectAt(0).text, 'Service 1', 'First item should be Service 1'); // First cell in first row

		await serviceList.search.input.focus();
		await serviceList.search.input.fillIn('Unknown service');
		await serviceList.search.input.enter();
		await serviceList.create.modifySearch.click();
		assert.equal(serviceList.search.input.value, '', 'Value of the search term should be empty');
	});

	test('it should search the table and update the health status', async function (assert) {
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this);

		await renderComponent();
		await serviceList.search.input.focus();
		await serviceList.search.input.enter();
		await serviceList.search.input.fillIn('Service 2');
		await serviceList.search.input.enter();

		await settled();

		await serviceList.table.rows.objectAt(0).statusCell.objectAt(0).click();
		await serviceList.table.rows.objectAt(0).statusSelectDropdown.objectAt(1).click();
		assert.equal(serviceList.table.rows.objectAt(0).statusCell.objectAt(0).option.text, 'Operational', 'Status is changed to Operational');

		await serviceList.search.clear.click();
		assert.equal(serviceList.table.rows.objectAt(1).statusCell.objectAt(0).option.text, 'Operational', 'Status is still set to Operational');
	});

	test('it should filter', async function (assert) {
		setUpUsersForMultiWorkspace();
		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.store.pushPayload(workspaceListData);
		await setUpCurrentView.call(this, 'all');
		// ARRANGE
		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });
		this.server.createList('service', 100, { workspace_id: 1, asset_type_id: 11 });

		// ACT
		await renderComponent();

		// ASSERT
		assert.notOk(serviceList.filter.pane.isVisible, 'Filter sidebar is not visible');
		await serviceList.filter.toggle.click();
		assert.ok(serviceList.filter.pane.isVisible, 'Filter sidebar is visible');
		await selectChoose('[data-test-field-name="impact"] .ember-basic-dropdown', 'High');
		assert.ok(serviceList.filter.pane.reset.isVisible, 'Reset is visible');
		await serviceList.filter.pane.reset.click();

		await selectChoose('[data-test-field-name="workspaceId"] .ember-basic-dropdown > div', 'Legal Admin');
		await selectChoose('[data-test-field-name="impact"] .ember-basic-dropdown', 'High');
		await selectChoose('[data-test-field-name="groupId"] .ember-basic-dropdown > div', 'Legal - Database Team');
		await serviceList.filter.pane.accessibleArea.focus();
		await serviceList.filter.pane.buttons.submit.click();

		const queryHash = JSON.stringify([
			{ value: [12], condition: 'workspace_id', operator: 'is_in' },
			{ value: ['high'], condition: 'impact', operator: 'is_in' },
			{ value: [14], condition: 'group_id', operator: 'is_in' }
		]);
		assert.ok(updateIndexPageStub.calledWithMatch({
			query_hash: queryHash
		}, {}), 'Called with filter query hash');
	});

	test('it should reset filter in empty view', async function (assert) {
		// ARRANGE
		await setUpCurrentView.call(this, 'all', {
			query_hash: JSON.stringify([{ value: ['unknown'], condition: 'impact', operator: 'is_in' }])
		});
		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });

		// ACT
		await renderComponent();
		await serviceList.create.resetFilter.click();

		// ASSERT
		assert.ok(updateIndexPageStub.calledWithMatch({ query_hash: null }, {}), 'Called with filter query hash null');
	});

	test('it should reset filter in trash view', async function (assert) {
		// ARRANGE
		await setUpCurrentView.call(this, 'deleted', {
			query_hash: JSON.stringify([{ value: ['high'], condition: 'impact', operator: 'is_in' }])
		});


		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });

		// ACT
		await renderComponent();

		await serviceList.create.reset.click();
		// ASSERT
		assert.ok(updateIndexPageStub.calledWithMatch({
			query_hash: null,
			trashed: true
		}, {}), 'Called with filter query hash');
	});

	test('it should search filter fields', async function (assert) {
		// ARRANGE
		await setUpCurrentView.call(this);
		this.server.createList('service', 100, { workspace_id: 1, asset_type_id: 11 });

		// ACT
		await renderComponent();
		await serviceList.filter.toggle.click();
		await serviceList.filter.pane.search.fillIn('impact');

		// ASSERT
		assert.equal(serviceList.filter.pane.fields.length, 1, 'Impact field is filtered');
	});

	test('it should change to trash view', async function (assert) {
		// ARRANGE
		await setUpCurrentView.call(this);
		this.server.loadFixtures('services');

		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });

		// ACT
		await renderComponent();

		await headerPageTitleContainer.viewPane.burgerMenu.click();
		await headerPageTitleContainer.viewPane.items.objectAt(1).click();
		await setUpCurrentView.call(this, 'deleted');

		await settled();

		// ASSERT
		assert.ok(updateIndexPageStub.calledWithMatch({}, { id: 'deleted' }), 'updateIndexpage should be called with correct view id');
	});

	test('it should show checkboxes in trash view', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['shm_post_ga_enhancement_p2']
		});
		// ARRANGE
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this, 'deleted');

		// ACT
		await renderComponent();

		// ASSERT
		assert.equal(serviceList.pagination.top.label.text, '1 - 3 of 3', 'Top Navigation is text');
		assert.notOk(serviceList.table.options.buttons.restore.isVisible, 'Restore button is hidden');
		assert.notOk(serviceList.table.options.buttons.deleteForever.isVisible, 'Delete forever button is hidden');
		assert.equal(serviceList.table.rows.length, 3, 'Total number of rows is 3');
		assert.ok(serviceList.table.options.selectAll.isVisible, 'Select All Checkbox should be visible');
		assert.equal(serviceList.table.checkboxCount, 3, '3 checkboxes for 3 items should be present');
	});

	test('it should restore from trash view', async function (assert) {
		// ARRANGE
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this, 'deleted');

		// ACT
		await renderComponent();
		await serviceList.table.rows.objectAt(0).data.objectAt(0).checkbox.click(); // click first item checkbox to restore

		// ASSERT
		// single item restore
		assert.equal(serviceList.table.rows.length, 3, 'Total number of rows is 3 before restore');
		await serviceList.table.options.buttons.restore.click();
		assert.equal(serviceList.table.rows.length, 2, 'Total number of rows is 2 after restoring an item');

		// bulk restore
		await serviceList.table.options.selectAll.click();
		await serviceList.table.options.buttons.restore.click();
		assert.equal(serviceList.table.rows.length, 0, 'Total number of rows is 0 after restoring all');
	});

	test('it should delete from trash view', async function (assert) {
		// ARRANGE
		setUpUsersForMultiWorkspace({}, { temp_features: ['shm_post_ga_enhancement_p2'] });
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this, 'deleted');

		// ACT
		await renderComponent();
		await serviceList.table.rows.objectAt(0).data.objectAt(0).checkbox.click(); // click first item checkbox to delete
		await settled();
		await serviceList.table.options.buttons.deleteForever.click();

		// ASSERT
		// single item delete
		assert.ok(deleteConfirmModal.isVisible, 'Delete Confirmation Modal is Visible');
		assert.equal(serviceList.table.rows.length, 3, 'Total number of rows is 3 before delete');
		await deleteConfirmModal.buttons.confirm.click();
		assert.equal(serviceList.table.rows.length, 2, 'Total number of rows is 2 after delete');

		// select all
		await serviceList.table.options.selectAll.click();
		await serviceList.table.options.buttons.deleteForever.click();
		await deleteConfirmModal.buttons.confirm.click();
		assert.equal(serviceList.table.rows.length, 0, 'Total number of rows is 0 after deleting all');
	});

	test('it should render status cell', async function(assert) {
		// ARRANGE
		this.server.loadFixtures('services');

		// ACT
		await renderComponent();

		assert.equal(serviceList.table.rows.objectAt(0).statusCell.objectAt(0).option.text, 'Operational', 'Status is Operational before change');
		await serviceList.table.rows.objectAt(0).statusCell.objectAt(0).click();
		await serviceList.table.rows.objectAt(0).statusSelectDropdown.objectAt(0).click();
		assert.equal(serviceList.table.rows.objectAt(0).statusCell.objectAt(0).option.text, 'Needs Attention', 'Status is changed to Needs Attention');
	});

	test('it should render custom cell', async function(assert) {
		// ARRANGE
		this.server.loadFixtures('services');
		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');

		// ACT
		await renderComponent();

		await serviceList.settings.toggle.click();
		await serviceList.settings.customFieldCount.click();
		await serviceList.settings.customFieldDate.click();
		await serviceList.settings.customFieldBoolean.click();
		await serviceList.settings.buttons.update.click();

		// ASSERT
		assert.equal(serviceList.table.rows.objectAt(0).data.objectAt(6).text, '1', 'Equal to 1');
		assert.equal(serviceList.table.rows.objectAt(0).data.objectAt(7).text, TimeUtil.getAbsoluteDateTextWithoutSecs('2022-02-22T13:30:24+05:30', this.moment, this.dateTimeFormats), 'Equal to date');
		assert.equal(serviceList.table.rows.objectAt(0).data.objectAt(8).text, 'Yes', 'Boolean field equal to Yes');
	});


	test('it should create service', async function (assert) {
		// ARRANGE
		const sucessFlashSpy = spyFlashMessage('success');
    const expectedMsg = this.intl.t('fs.services.status_texts.create_success');

		// ACT
		await renderComponent();
		await serviceList.create.button.click();

		// ASSERT
		assert.ok(serviceCreateForm.isVisible, 'Create Service Form is Visible');
		await serviceCreateFooter.cancel.click();
		assert.notOk(serviceCreateForm.isVisible, 'Create Service Form is not Visible on Canceling form');
		await serviceList.create.button.click();
		await serviceCreateForm.name.fillIn('My New Service');
		await serviceCreateFooter.save.click();
		assert.ok(await sucessFlashSpy.calledWith(expectedMsg), 'Success messge displayed');
	});

	test('it should handle failure in create service', async function (assert) {
		// ARRANGE
		this.server.post('/api/_/services', errorResponse);
		const failureFlashSpy = spyFlashMessage('danger');
    const expectedMsg = this.intl.t('fs.services.status_texts.create_failure');

		// ACT
		await renderComponent();
		await serviceList.create.button.click();
		await serviceCreateForm.name.fillIn('My New Service 1');

		// ASSERT
		await serviceCreateFooter.save.click();
		assert.ok(await failureFlashSpy.calledWith(expectedMsg), 'Error messge displayed');
	});

	test('it should show failure message when list call fails', async function (assert) {
		// ARRANGE
		this.server.get('/api/_/services', errorResponse);
		const failureFlashSpy = spyFlashMessage('danger');
    const expectedMsg = this.intl.t('fs.errors.something_went_wrong');

		// ACT
		await renderComponent();

		// ASSERT
		assert.ok(await failureFlashSpy.calledWith(expectedMsg), 'Error messge displayed');
	});

	test('it should redirect to last page if page is queried with page number exceeding last page', async function (assert) {
		// ARRANGE
		this.server.createList('service', 100);
		await setUpCurrentView.call(this, 'all', { page: 50 });
		const updateIndexPageStub = sinon.stub();
		this.setProperties({ updateIndexPage: updateIndexPageStub });

		// ACT
		await renderComponent();

		// ASSERT
		assert.ok(updateIndexPageStub.calledWithMatch({ page: 4 }, {}), 'Called with last page number query hash');
	});

	test('it should enable services', async function (assert) {
		// ARRANGE
		this.server.get('/api/_/asset_types/subtypes', () => ({
			asset_types: SERVICE_TYPES.map((service) => service.id === 11 ? ({ ...service, visible: false }) : service)
		}));

		// ACT
		await renderComponent();
		await serviceList.create.button.click();
		await enableServiceTypeModal.buttons.cancel.click();
		await serviceList.create.button.click();
		await enableServiceTypeModal.buttons.confirm.click();

		// ASSERT
		assert.ok(serviceCreateForm.isVisible, 'Create Service Form should be visible');
	});

	test('it should show empty state when search returns no results', async function (assert) {
		// ARRANGE
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this);

		// ACT
		await renderComponent();
		await serviceList.search.input.focus();
		await serviceList.search.input.enter();
		await serviceList.search.input.fillIn('NonExistentService');
		await serviceList.search.input.enter();
		await settled();

		// ASSERT
		const emptyState = document.querySelector('.no-result');
		assert.ok(emptyState, 'Empty state container should be visible');
		
		const emptyStateImage = emptyState.querySelector('img[src="/a/assets/images/empty-states/empty-services.svg"]');
		assert.ok(emptyStateImage, 'Empty state image should be present');
		
		const emptyStateTitle = emptyState.querySelector('h2.title');
		assert.ok(emptyStateTitle, 'Empty state title should be present');
		assert.equal(emptyStateTitle.textContent.trim(), 'No results found', 'Empty state title should display correct text');
		
		const clearSearchButton = serviceList.create.modifySearch;
		assert.ok(clearSearchButton.isVisible, 'Clear search button should be visible');
		
		// Test that clicking clear search button clears the search
		await clearSearchButton.click();
		await settled();
		assert.equal(serviceList.search.input.value, '', 'Search input should be cleared');
		assert.equal(serviceList.table.rows.length, 2, 'All services should be displayed after clearing search');
	});

	test('should hide potential services link when isD42Enabled is true', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isD42Enabled: true,
		});
		this.server.loadFixtures('services');
		await setUpCurrentView.call(this);

		await renderComponent();
		await settled();

		const potentialServicesLink = document.querySelector('#right-section-actions a[href*="potential-services"]');
		assert.notOk(potentialServicesLink, 'Potential Services link is not rendered when isD42Enabled is true');
	});

	test('should show potential services link when Device42 flag is disabled and AMS is enabled', async function (assert) {
		assert.expect(2);

		stubCurrentAccount({
			...TEST_ACCOUNT,
			isD42Enabled: false,
		});

		// The adapter uses pathForType = 'asset-candidates' (hyphen)
		this.server.get('/api/_/asset-candidates', () => ({
			asset_candidates: [],
			meta: { count: 5 }
		}));

		this.server.loadFixtures('services');
		await setUpCurrentView.call(this);

		await renderComponent();
		await settled();

		const potentialServicesLink = document.querySelector('#right-section-actions a[href*="potential-services"]');
		assert.ok(potentialServicesLink, 'Potential Services link is rendered when isD42Enabled is false and AMS is enabled');

		const countAttr = potentialServicesLink.getAttribute('data-count');
		assert.equal(countAttr, '5', 'Potential count is displayed correctly');
	});

	test('canShowAlertBanner returns false when isD42Enabled is true (covers line 74)', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isD42Enabled: true,
		});

		// Even with a potential count, banner should not show when isD42Enabled is true
		this.server.get('/api/_/asset-candidates', () => ({
			asset_candidates: [],
			meta: { count: 5 }
		}));

		this.server.loadFixtures('services');
		await setUpCurrentView.call(this);

		await renderComponent();
		await settled();

		// canShowAlertBanner early-returns false at line 74 when isD42Enabled is true
		const potentialServicesLink = document.querySelector('#right-section-actions a[href*="potential-services"]');
		assert.notOk(potentialServicesLink, 'Potential Services link is NOT rendered when isD42Enabled is true');
	});
});
