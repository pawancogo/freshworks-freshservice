import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { run } from '@ember/runloop';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { STATUS_OPTIONS, RANGE_OPTIONS, DEFAULT_EXPORT_OPTION } from 'freshservice/constants/common/export_module_fields';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import exportPage from 'freshservice/tests/pages/components/ui-components/export-module-fields/export-module-fields';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import TICKET_FILTERS from 'freshservice/mirage/fixtures/ticket-filters';
import Service from '@ember/service';
import { Response } from 'miragejs';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const MOCK_DATA = {
	config: {
		module: 'ticket',
		API: {
			exportFieldsURL: 'tickets/export',
		},
	},
	selectedHeaders: [
		{
			name: 'subject',
			default: true,
			isNestedChildField: false,
			nested: null,
			selected: true,
		},
		{
			name: 'category',
			default: true,
			isNestedChildField: false,
			nested: Array(2),
			selected: true,
		},
		{
			name: 'sub_category',
			default: true,
			isNestedChildField: true,
		},
		{
			name: 'item_category',
			default: true,
			isNestedChildField: true,
		},
		{
			key: 'ff_int02.cust_dep_l1',
			default: false,
			isNestedChildField: true,
			nested: Array(2),
			selected: true
		},
		{
			name: 'cust_dep_l2',
			default: true,
			isNestedChildField: true,
		},
		{
			name: 'cust_dep_l3',
			default: true,
			isNestedChildField: true,
		},
		{
			name: 'requester',
			default: true,
			isNestedChildField: false,
			nested: null,
			selected: true,
		}
	]
};

const MOCK_DATA_PROBLEMS = {
	...MOCK_DATA,
	config: {
		module: 'problem',
		API: {
			exportFieldsURL: 'problems/export',
		},
	}
};

const MOCK_DATA_CHANGES = {
	...MOCK_DATA,
	config: {
		module: 'change',
		API: {
			exportFieldsURL: 'changes/export',
		},
	}
};

const STUB_CURRENT_ACCOUNT = {
	temp_features: ['archived_ticket_export']
};

// Render helper function
async function renderComponent() {
    await render(hbs`<UiComponents::ExportModuleFields
		@modalOpen={{this.modalOpen}}
		@callback={{this.callback}}
		@config={{this.config}}
		@selectedHeaders={{this.selectedHeaders}}
		@hasExportEnhancements = {{this.hasEntityExportEnhancements}}
		@hasAdvancedFiltersFeature = {{this.hasAdvancedFiltersFeature}}
		@selectedFilter={{this.selectedFilter}}/>`);
}

const ADVANCED_QUERY_HASH = {
	all: [
		{
			condition: "status",
			operator: "is_in",
			type: "default",
			value: ['2']
		},
		{
			condition: "workspace_id",
			operator: "is",
			type: "default",
			value: 2
		},
	]
}

class MockModuleService extends Service {
	viewAdvancedQueryHash = ADVANCED_QUERY_HASH;
}

module('Integration | Component | ui-components | export-module-fields', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
		set(this, 'store', this.owner.lookup('service:store'));
		stubCurrentAccount(STUB_CURRENT_ACCOUNT);
	});

	test('Should render export modal with default fields', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		assert.equal(exportPage.form.hasFieldExportFormat, 3);
		assert.ok(exportPage.form.hasFieldStatusDropdown);
		assert.ok(exportPage.form.hasFieldRangeDropdown);
		assert.ok(exportPage.form.hasFieldSelectAll);
		assert.equal(exportPage.form.countAllExportFields, 83);

		assert.equal(exportPage.form.readSelectedCountText, '3')
	});

	test('Should toggle date-range field', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		assert.notOk(exportPage.form.hasFieldDateRange);

		await FormFields.selectBasicDropdown('range-dropdown', this.intl.t(RANGE_OPTIONS.setDate.label));
		assert.ok(exportPage.form.hasFieldDateRange);

		await FormFields.selectBasicDropdown('range-dropdown', this.intl.t(RANGE_OPTIONS.yesterday.label));
		assert.notOk(exportPage.form.hasFieldDateRange);
	});

	test('Should toggle start date and end date fields', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			hasEntityExportEnhancements: true,
			config: MOCK_DATA.config
		});

		await await renderComponent();

		assert.notOk(exportPage.form.hasStartDateField);
		assert.notOk(exportPage.form.hasEndDateField);

		await FormFields.selectBasicDropdown('range-dropdown', this.intl.t(RANGE_OPTIONS.setDate.label));
		assert.ok(exportPage.form.hasStartDateField);
		assert.ok(exportPage.form.hasEndDateField);

		await FormFields.selectBasicDropdown('range-dropdown', this.intl.t(RANGE_OPTIONS.yesterday.label));
		assert.notOk(exportPage.form.hasStartDateField);
		assert.notOk(exportPage.form.hasEndDateField);
	});

	test('Should render filter & export fields with default values', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		const exportFormat = await FormFields.getDataForField('export_format', true);
		assert.equal(exportFormat.selected.value, DEFAULT_EXPORT_OPTION.export_format);

		const selectedStatusOption = FormFields.getBasicDropdownSelectedText('status-dropdown');
		assert.equal(selectedStatusOption, this.intl.t(STATUS_OPTIONS[this.config.module].created_at.label));

		const selectedRangeOption = FormFields.getBasicDropdownSelectedText('range-dropdown');
		assert.equal(selectedRangeOption, this.intl.t(RANGE_OPTIONS.lastMonth.label));

		assert.true(exportPage.form.areDefaultExportsChecked(this.config.module).get());
	});

	test('Should toggle exports fields on select all', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		assert.false(exportPage.form.areAllExportsChecked);

		await exportPage.form.clickSelectAll();
		assert.true(exportPage.form.areAllExportsChecked);

		await exportPage.form.clickSelectAll();
		assert.false(exportPage.form.areAllExportsChecked);
	});

	test('Should select and submit exports fields for archived tickets view', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const SELECTED_FILTER  = {
			id: 'archived_tickets',
			name: 'Archived',
			default: true,
			queryHash: [
				{
					condition: 'created_at',
					operator: 'is_greater_than',
					value: 'one_year',
					type: 'default',
				},

			],
			order_by: 'created_at',
			order_type: 'desc',
		}

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: SELECTED_FILTER,
			config: MOCK_DATA.config
		});

		await renderComponent();

		await exportPage.form.performExport();
		assert.true(successFlash.calledOnce);

	});

	test('Should toggle nested fields on parent select', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		assert.false(exportPage.form.areCategoryNestedFieldChecked);

		await exportPage.form.clickCategoryField();
		assert.true(exportPage.form.areCategoryNestedFieldChecked);

		await exportPage.form.clickCategoryField();
		assert.false(exportPage.form.areCategoryNestedFieldChecked);
	});

	test('Should not affect checked parent on nested field select', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		await exportPage.form.clickCategoryField();

		await exportPage.form.clickANestedCategory();
		assert.true(exportPage.form.isCategoryFieldChecked);
	});

	test('Should render export fields with selectedHeaders', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		assert.true(exportPage.form.isSubjectFieldChecked);
		assert.true(exportPage.form.isCategoryFieldChecked);
		assert.true(exportPage.form.areCategoryNestedFieldChecked);
	});

	test('Should disable export button if all export fields are unchecked', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		await exportPage.form.clickSelectAll();
		await exportPage.form.clickSelectAll();

		assert.ok(exportPage.form.disabledExport);
	});

	test('Should close modal on cancel click', async function(assert) {
		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			config: MOCK_DATA.config
		});

		await renderComponent();

		await exportPage.form.clickCancel()
		assert.notOk(exportPage.form.exists);
	});

	test('Should submit form on export click', async function(assert) {
		const errorFlash = spyFlashMessage('success');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			config: MOCK_DATA.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		await exportPage.form.checkExportFormatExcel();
		await FormFields.selectBasicDropdown('status-dropdown', this.intl.t(STATUS_OPTIONS[this.config.module].resolved_at.label));
		await FormFields.selectBasicDropdown('range-dropdown', this.intl.t(RANGE_OPTIONS.setDate.label));
		await exportPage.form.clickSelectAll();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should submit form on export click with selected filters', async function(assert) {
		const errorFlash = spyFlashMessage('success');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			config: MOCK_DATA.config,
			selectedFilter: { queryHash: [], id: 1, name: 'All Tickets',  is_additional_filters_applied: false }
		});

		await renderComponent();

		await exportPage.form.checkExportFormatExcel();
		await FormFields.selectBasicDropdown('status-dropdown', this.intl.t(STATUS_OPTIONS[this.config.module].resolved_at.label));
		await FormFields.selectBasicDropdown('range-dropdown', this.intl.t(RANGE_OPTIONS.setDate.label));
		await exportPage.form.clickSelectAll();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should submit and show random error on endpoint error-response', async function(assert) {
		this.server.post('api/_/tickets/export', { errors: ['Error'] }, 500);
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			config: MOCK_DATA.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error on endpoint error-response when the export limit is exceeded', async function(assert) {
		this.server.post('api/_/tickets/export', {
			message: this.intl.t('fs.common.export_fields.export_limit_exceed_msg')
		},302);
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			config: MOCK_DATA.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error on ticket_form_fields endpoint error mock', async function(assert) {
		const errorFlash = spyFlashMessage('danger');

		this.server.get('/api/_/ticket_form_fields', { errors: ['Error'] }, 500);

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			config: MOCK_DATA.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should display selectedview in the export modal', async function(assert) {
		// Arrange
		const SELECTED_FILTER  = {
			...TICKET_FILTERS[0]
		};

		setProperties(this, {
			modalOpen: true,
			selectedHeaders: [],
			config: MOCK_DATA.config,
			selectedFilter: SELECTED_FILTER,
			hasEntityExportEnhancements: true, //erm check
			callback: (modalState) => this.exportModalActive = modalState
		});

		// Act
		await renderComponent();

		// Assert
		assert.equal(exportPage.selectedView, this.selectedFilter.name, 'selected view displayed');
		assert.notOk(exportPage.hasExportAdditionalInfo, 'Additional info not shown when no filter applied');

		// Act
		await run(() => set(this, 'selectedFilter.hasDirtyAttributes', true));

		// Assert
		assert.ok(exportPage.hasExportAdditionalInfo, 'Additional info shown when filter applied on top of view');
	});


	/**
	 * Problem related test cases
	 */
	test('Should render problem export modal with default fields', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			hasEntityExportEnhancements: true,
			config: MOCK_DATA_PROBLEMS.config
		});

		await renderComponent();

		assert.equal(exportPage.form.hasFieldExportFormat, 3);
		assert.ok(exportPage.form.hasFieldStatusDropdown);
		assert.ok(exportPage.form.hasFieldRangeDropdown);
		assert.ok(exportPage.form.hasFieldSelectAll);
		assert.equal(exportPage.form.countAllExportFields, 35);
		assert.equal(exportPage.form.readSelectedCountText, '7');
	});

	test('Should submit problem export and show random error on endpoint error-response', async function(assert) {
		this.server.post('api/_/problems/export', { errors: ['Error'] }, 500);
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			hasEntityExportEnhancements: true,
			config: MOCK_DATA_PROBLEMS.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error on problem_form_fields endpoint error mock', async function(assert) {
		this.server.fieldsConfig = { throwError: true };

		const errorFlash = spyFlashMessage('danger');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			hasEntityExportEnhancements: true,
			selectedHeaders: MOCK_DATA_PROBLEMS.selectedHeaders,
			config: MOCK_DATA_PROBLEMS.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		assert.ok(errorFlash.calledOnce);
	});


	/**
	 *  Change related test cases
	 */
	test('Should render change export modal with default fields', async function(assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			selectedFilter: {},
			hasEntityExportEnhancements: true,
			config: MOCK_DATA_CHANGES.config
		});

		await renderComponent();

		assert.equal(exportPage.form.hasFieldExportFormat, 3);
		assert.ok(exportPage.form.hasFieldStatusDropdown);
		assert.ok(exportPage.form.hasFieldRangeDropdown);
		assert.ok(exportPage.form.hasFieldSelectAll);
		assert.equal(exportPage.form.countAllExportFields, 41);

		assert.equal(exportPage.form.readSelectedCountText, '7');
	});

	test('Should submit change export and show random error on endpoint error-response', async function(assert) {
		this.server.post('api/_/changes/export', { errors: ['Error'] }, 500);
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: [],
			hasEntityExportEnhancements: true,
			config: MOCK_DATA_CHANGES.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error on change form fields api endpoint error mock', async function(assert) {
		this.server.fieldsConfig = { throwError: true };

		const errorFlash = spyFlashMessage('danger');

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			hasEntityExportEnhancements: true,
			selectedHeaders: MOCK_DATA_CHANGES.selectedHeaders,
			config: MOCK_DATA_CHANGES.config,
			selectedFilter: { queryHash: [] }
		});

		await renderComponent();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should show error while exporting the tickets with advance filter', async function(assert) {
		this.server.post('api/_/tickets/export', { errors: ['Error'] }, 500);

		const errorFlash = spyFlashMessage('danger');
		this.owner.register('service:tickets', MockModuleService);

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			hasEntityExportEnhancements: true,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			config: MOCK_DATA.config,
			selectedFilter: { advancedQueryHash: ADVANCED_QUERY_HASH },
			hasAdvancedFiltersFeature: true
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.ok(errorFlash.calledOnce);
	});

	module('ensureWorkspaceInQueryHash (basic export path)', function () {
		test('ticket export POST prepends GLOBAL workspace_id to data_hash when filter has no workspace', async function (assert) {
			let requestBody;
			this.server.post('api/_/tickets/export', (_schema, request) => {
				requestBody = JSON.parse(request.requestBody);
				return new Response(204, {}, '');
			});
			const successFlash = spyFlashMessage('success');

			setProperties(this, {
				modalOpen: true,
				callback: (modalState) => (this.exportModalActive = modalState),
				selectedHeaders: [],
				config: MOCK_DATA.config,
				selectedFilter: {
					id: 1,
					name: 'All Tickets',
					queryHash: [],
				},
			});

			await renderComponent();
			await exportPage.form.performExport();

			assert.ok(successFlash.calledOnce, 'export succeeds');
			assert.ok(Array.isArray(requestBody.data_hash), 'data_hash is an array');
			assert.equal(requestBody.data_hash.length, 1, 'only workspace filter when queryHash was empty');
			assert.equal(requestBody.data_hash[0].condition, 'workspace_id');
			assert.equal(requestBody.data_hash[0].operator, 'is');
			assert.equal(requestBody.data_hash[0].type, 'default');
			assert.equal(requestBody.data_hash[0].value, String(GLOBAL_WORKSPACE_DISPLAY_ID));
		});
	});
	test('when in multi-workspace mode and tickets module, should add workspace_id to export request body', async function(assert) {
		stubCurrentAccount({
			...STUB_CURRENT_ACCOUNT,
			isMultiWorkspaceMode: true,
		});

		let exportRequestBody = null;
		this.server.post('api/_/tickets/export', (schema, request) => {
			exportRequestBody = typeof request.requestBody === 'string'
				? JSON.parse(request.requestBody)
				: request.requestBody;
			return { message: 'success' };
		});

		const SELECTED_FILTER_WITH_WORKSPACE = {
			queryHash: [
				{ condition: 'workspace_id', operator: 'is', type: 'default', value: 2 },
			],
		};

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			config: MOCK_DATA.config,
			selectedFilter: SELECTED_FILTER_WITH_WORKSPACE,
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.notStrictEqual(exportRequestBody, null, 'export request was made');
		assert.true(Object.prototype.hasOwnProperty.call(exportRequestBody, 'workspace_id'), 'workspace_id should be present in request body in multi-workspace mode');
		assert.ok(
			Number.isFinite(exportRequestBody.workspace_id),
			'workspace_id should be a number'
		);
	});

	test('when in single workspace mode and tickets module, should not add workspace_id to export request body', async function(assert) {
		stubCurrentAccount({
			...STUB_CURRENT_ACCOUNT,
			isMultiWorkspaceMode: false,
		});

		let exportRequestBody = null;
		this.server.post('api/_/tickets/export', (schema, request) => {
			exportRequestBody = typeof request.requestBody === 'string'
				? JSON.parse(request.requestBody)
				: request.requestBody;
			return { message: 'success' };
		});

		setProperties(this, {
			modalOpen: true,
			callback: (modalState) => this.exportModalActive = modalState,
			selectedHeaders: MOCK_DATA.selectedHeaders,
			config: MOCK_DATA.config,
			selectedFilter: { queryHash: [] },
		});

		await renderComponent();

		await exportPage.form.performExport();

		assert.notStrictEqual(exportRequestBody, null, 'export request was made');
		assert.false(Object.prototype.hasOwnProperty.call(exportRequestBody, 'workspace_id'), 'workspace_id should not be present in request body in single workspace mode');
	});
});
