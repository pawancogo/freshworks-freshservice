import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	render,
	triggerKeyEvent,
	settled,
	triggerEvent,
} from '@ember/test-helpers';
import { triggerKeyDown } from 'ember-keyboard';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import ViewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/view-query-form';
import {
	PIR_VIEW_ID
} from 'freshservice/constants/post-incident-reports/list';

import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import PIR_LIST from 'freshservice/tests/pages/components/module-pir/list';
import SELECT_MAJOR_INCIDENT from 'freshservice/tests/pages/components/module-pir/select-major-incident';
import BrowserUtils from 'freshservice/utils/browser-utils';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

const TEST_USER = {
  preferences: { post_incident_report_ui_preference: 'table' },
  userData: {
    privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23], create_post_incident_report: [8, 11, 9, 12, 23]}
  }
}

module('integration | component | module-pir/list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.workspaces = this.owner.lookup('service:workspaces');

		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(TEST_USER);

		const sinon = getSinonContext();
		// eslint-disable-next-line ember/no-private-routing-service
		const router = this.owner.lookup('service:router');

		this.server.loadFixtures(
			'post-incident-report-table-headers',
			'agentsGroups'
		);
		const payload = {
			data: {
				id: PIR_VIEW_ID,
				type: 'module-view',
				attributes: {
					queryHash: []
				}
			}
		};	
		const moduleViewModelRecord = this.store.push(payload);
		const model = {
			modelParams: {
			page: 1,
			per_page: 30,
			order_by: 'created_at',
			order_type: 'desc',
			query_hash: []
			},
			selectedView: moduleViewModelRecord
		};

		const updateIndexPageSpy = sinon.spy();
		let isCurrentBrowserStub = sinon.stub(BrowserUtils, 'isCurrentBrowser');

		setProperties(this, {
			sinon,
			router,
			successFlash: spyFlashMessage('success'),
			dangerFlash: spyFlashMessage('danger'),
			model,
			updateIndexPage: updateIndexPageSpy,
			isCurrentBrowserStub,
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:workspace');
	});
 
	/**
	 * Applies filters based on the provided mockData object and performs assertions to verify the application of these filters.
	 * 
	 * The function handles different types of filters including range fields, dropdowns (both single and multi-select), and checkboxes.
	 * It applies the filters by interacting with the ViewQueryForm.
	 * 
	 * @param {Object} mockData - An object containing arrays for rangeFields, dropdowns, and the state for a checkbox.
	 * @param {Object} assert
	 */
	async function applyFilters(mockData, assert, updateIndexPage) {
		if (mockData.rangeFields) {
			for (let i = 0; i < mockData.rangeFields.length; i++) {
				let [name, value] = mockData.rangeFields[i];
				await FormFields.selectSingleByText(name, value);
				await ViewQueryForm.dateRange.open();
				await ViewQueryForm.dateRange.select();
				assert.equal(FormFields.getPSDropdownSelectedTextByName(name), value, 'The dropdown includes the expected text');
			}
		}

		for (let i = 0; i < mockData.dropdowns.length; i++) {
			let [name, value, isMulti, search] = mockData.dropdowns[i];
			if (isMulti) {
				if (search) {
					for (let j = 0; j < value.length; j++) {
						await FormFields.autocompleteSelectMultipleByText(name, value[j]);
					}
				} else {
					for (let j = 0; j < value.length; j++) {
						await FormFields.selectSingleByText(name, value[j]);
					}
				}
				assert.equal(
					FormFields.getPSMultiSelectTextsByName(name),
					value.join(','), 'The dropdown includes the expected text'
				);
			} else {
				await FormFields.selectSingleByText(name, value);
				assert.ok(FormFields.getPSDropdownSelectedTextByName(name).includes(value), 'The dropdown includes the expected text');
			}
		}

		let input = await FormFields.clickCheckbox('state', 'draft');
		assert.ok(FormFields.isCheckBoxChecked(input), 'The checkbox is checked');
		await ViewQueryForm.applyFilter();

		assert.ok(updateIndexPage.calledOnce, 'Filters are applied with the given mock data'); // TODO: Will later change with calledWith
	}

	const renderComponent = async () => {
		await render(hbs`
    <ModulePir::List
      @modelParams={{this.model.modelParams}}
      @selectedView={{this.model.selectedView}}
      @updateIndexPage = {{this.updateIndexPage}} />
    `);
	};

	test('it renders list of post incident reports', async function (assert) {
		this.server.createList('post-incident-report', 5);

		await renderComponent();

		assert.equal(
			PIR_LIST.header.text,
			t('fs.post_incident_report.title'),
			'Post Incident Reports List Page rendered successfully'
		);
		assert.equal(
			PIR_LIST.content.table.totalRows,
			5,
			'Totally 5 rows are rendered in the PIR Table'
		);
	});

	test('should renders pagination if there are more than 30 rows and clicking it will load next items', async function (assert) {
		this.server.createList('post-incident-report', 35);
		stubCurrentUser({userId: 21, ...TEST_USER});

		await renderComponent();

		assert.equal(
			PIR_LIST.content.table.totalRows,
			30,
			'Totally 30 rows are rendered in the PIR Table in page 1'
		);
		assert.ok(
			PIR_LIST.content.table.pagination.nextBtn.isVisible,
			'Showing next button in pagination as there are more than 30rows in the table'
		);

		await PIR_LIST.content.table.pagination.nextBtn.click();

		assert.ok(
			this.updateIndexPage.calledWith({
				page: 2,
				per_page: 30,
				order_by: 'created_at',
				order_type: 'desc',
				query_hash: []
			}),
			'Navigated to next page after clicking the next button'
		);
	});

	test('should goes to PIR details page route when we click or press enter on specific row in the PIR table', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');

		this.server.createList('post-incident-report', 10);

		await renderComponent();

		await triggerKeyEvent(
			PIR_LIST.content.table.body.firstRow,
			'keydown',
			'Enter'
		);

		assert.ok(
			this.router.transitionTo.calledWith(
				'tickets.show.post-incident-report.show',
				1
			),
			'Navigated to PIR details page after pressing enter for the selected row in the Table'
		);
	});

	test('should goes to next page by pressing (Alt + Right) in the keyboard', async function (assert) {
		this.server.createList('post-incident-report', 35);

		await renderComponent();

		assert.notOk(
			PIR_LIST.content.table.pagination.nextBtn.isDisabled,
			'Showing next button in pagination as there are more than 30rows in the table'
		);

		await triggerKeyDown('Alt+ArrowRight');

		await settled();

		assert.ok(
			this.updateIndexPage.calledWith({
				page: 2,
				per_page: 30,
				order_by: 'created_at',
				order_type: 'desc',
				query_hash: []
			}),
			'Navigated to next page after clicking the pressing Alt+ArrowRight'
		);
	});

	test('should goes to previous page by pressing (Alt + Left) in the keyboard', async function (assert) {
		this.server.createList('post-incident-report', 35);

		this.model.modelParams= {
			page: 2,
			per_page: 30,
		};

		await renderComponent();

		assert.notOk(
			PIR_LIST.content.table.pagination.prevBtn.isDisabled,
			'Showing previous button in pagination as we are in page 2 and there are more than 30rows in the table'
		);

		await triggerKeyDown('Alt+ArrowLeft');

		await settled();

		assert.ok(
			this.updateIndexPage.calledWith({
				page: 1,
				per_page: 30,
			}),
			'Navigated to previous page after clicking the pressing Alt+ArrowLeft'
		);
	});

	test('should throw error if the BE is returning 500', async function (assert) {
		this.server.get(
			'/api/_/post-incident-reports',
			() => {
				return {
					errors: [],
				};
			},
			500
		);

		await renderComponent();

		assert.ok(
			this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
			'Shown toaster message if there is BE Error'
		);
	});

	test('should select the column from column customizer and select the columns in the table', async function (assert) {
		this.server.createList('post-incident-report', 5);
		await renderComponent();
		assert.equal(
			PIR_LIST.content.table.totalColumns,
			7,
			'Totally 7 columns are rendered in the PIR Table'
		);
		await PIR_LIST.content.table.columnCustomiser.columnCustomiserModal.click();
		await PIR_LIST.content.table.columnCustomiser.headers
			.objectAt(6)
			.checkbox.click();
		await PIR_LIST.content.table.columnCustomiser.footer.updateBtn.click();
		assert.equal(
			PIR_LIST.content.table.totalColumns,
			8,
			'Totally 8 columns are rendered after selection from column customizer in the PIR Table'
		);
	});

	test('should verify the sorting of the columns in the table', async function (assert) {
		this.server.createList('post-incident-report', 5);

		await renderComponent();
		assert.ok(
			PIR_LIST.content.table.sortBy.isVisible,
			'Sort by dropdown is visible'
		);
		await PIR_LIST.content.table.sortBy.trigger.click();

		// Select status option
		const options = PIR_LIST.content.table.sortBy.sortOptions;
		await options.objectAt(1).click();
		assert.ok(
			this.updateIndexPage.calledWith({
				order_by: 'state',
				order_type: 'desc',
				page: 1,
				per_page: 30,
				query_hash: []
			}),
			'Sort by status should be in descending order'
		);

		await renderComponent();
		await PIR_LIST.content.table.sortBy.trigger.click();

		// Select Ascending option
		await options.objectAt(2).click();
		assert.ok(
			this.updateIndexPage.calledWith({
				order_by: 'created_at',
				order_type: 'asc',
				page: 1,
				per_page: 30,
				query_hash: []
			}),
			'Sort by status should be in ascending order'
		);
	});

	test('should verify the hover card states', async function (assert) {
		this.server.createList('post-incident-report', 5, 'withImpactedServices');

		await renderComponent();
		await triggerEvent(
			PIR_LIST.content.table.body.ticketIdHoverCard.objectAt(0).selector,
			'mouseenter'
		);
		assert.ok(
			PIR_LIST.content.table.body.ticketIdHoverCard.objectAt(0).content
				.isVisible,
			'Hover card is visible for ticket cell'
		);
		assert.ok(
			PIR_LIST.content.table.body.ticketIdHoverCard.objectAt(0).content.details
				.isVisible,
			'Hover card details is visible for ticket cell'
		);
		await triggerEvent(
			PIR_LIST.content.table.body.impactedServicesHoverCard.objectAt(0)
				.selector,
			'mousedown'
		);
		assert.ok(
			PIR_LIST.content.table.body.impactedServicesHoverCard.objectAt(0).content
				.isVisible,
			'Card for impacted services is visible'
		);
	});

	test('it handles Firefox and Safari specific behavior of hover cards', async function (assert) {
		this.isCurrentBrowserStub.withArgs('Firefox').returns(true);
		this.server.createList('post-incident-report', 5, 'withImpactedServices');

		await renderComponent();
		await triggerEvent(
			PIR_LIST.content.table.body.ticketIdHoverCard.objectAt(0).selector,
			'mouseenter'
		);

		let tableElement = document.querySelector('.ember-table-overflow');
		assert.strictEqual(
			window.getComputedStyle(tableElement).overflowX,
			'hidden'
		);

		await triggerEvent(
			PIR_LIST.content.table.body.ticketIdHoverCard.objectAt(0).selector,
			'mouseleave'
		);
		assert.strictEqual(
			window.getComputedStyle(tableElement).overflowX,
			'visible'
		);
	});

	test('Shows the select major incident side modal once we click new pir button', async function (assert) {
		this.server.createList('post-incident-report', 5, 'withImpactedServices');

		this.workspaces.getCurrentUserWorkspaces = () => {
			return [
				{
					id: 8,
					templateType: 'it'
				},
				{
					id: 11,
					templateType: 'it'
				}
			];
		}

		await renderComponent();
		
		await PIR_LIST.content.table.tableOptions.newPirBtn.click();

		assert.ok(SELECT_MAJOR_INCIDENT.isPresent, 'Select major side modal is opened after clicking new pir button');
	})

	test(`Should be able to toggle sidebar by clicking filter icon and apply the filters`, async function (assert) {
		assert.expect(9);
		let TEST_ACC = wsAccountSetup(this.server, this.store);
		stubCurrentAccount(TEST_ACC);
		await this.store.findAll('workspace');

		await renderComponent();
		assert.ok(PIR_LIST.sidebar.isVisible, 'Filter sidebar exists');
		await PIR_LIST.filterToggle.click();
		assert.notOk(PIR_LIST.sidebar.isVisible, 'Filter sidebar not exists');
		await PIR_LIST.filterToggle.click();

		let services = this.server.createList('service', 2);
		let MOCK_DATA = {
			dropdowns: [
				['impacted_services', [services[0].name], true, true],
				['updated_by', [`Thomas (${t('fs.common.me')})`], true],
				['workspace_id', 'HR Admin'],
			],
		};
		await applyFilters(MOCK_DATA, assert, this.updateIndexPage);

		assert.ok(ViewQueryForm.discardChanges.visible, 'Reset button is visible');
		await ViewQueryForm.discardChanges.click();
		let applyFilterBtn = document.querySelector('.module-view-query-form-submit');
    assert.ok(applyFilterBtn.classList.contains('disabled'), 'The apply filter button should be disabled after reset');
	});
});
