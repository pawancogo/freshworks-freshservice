import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module(
	'Integration | Component | ui-components/ember-table-wrapper/ember-table-component',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			stubCurrentUser();
			stubCurrentAccount();
		});

		test('Basic render check', async function (assert) {
			const stub = sinon.stub();

			// Mock data
			const mockColumns = [
				{
					name: 'id',
					valuePath: 'id',
					label: 'Id Column',
					position: 1,
					nested: null,
					hidden: false,
					isResizable: true,
					isSortable: false,
					sortKey: 'id',
					width: 35,
					minWidth: 35,
				},
				{
					name: 'subject',
					valuePath: 'subject',
					label: 'Subject',
					position: 2,
					nested: null,
					hidden: false,
					isResizable: true,
					isSortable: false,
					sortKey: 'subject',
					width: 390,
					minWidth: 100,
				},
				{
					name: 'created_at_date',
					valuePath: 'createdAt',
					label: 'Created Date',
					position: 3,
					nested: null,
					hidden: false,
					isResizable: true,
					isSortable: false,
					sortKey: 'created_at',
					width: 160,
					minWidth: 100,
				},
			];
			const mockRows = [
				{
					id: '10001',
					subject: 'Issue 1',
					createdAt: '2022-12-02T13:43:20+05:30',
				},
				{
					id: '10002',
					subject: 'Issue 2',
					createdAt: '2022-12-03T13:43:20+05:30',
				},
				{
					id: '10003',
					subject: 'Issue 3',
					createdAt: '2022-12-04T13:43:20+05:30',
				},
			];
			const mockSortColumns = [{ labelKey: "Id Column", sortKey: "id" }];

			this.setProperties({
				columns: mockColumns,
				rows: mockRows,
				sortColumns: mockSortColumns,
				rowSelectionCallback: stub,
				resetSelection: false,
				selectedRows: [],
				importButtonAction: sinon.spy()
			})

			await render(hbs`
				<UiComponents::EmberTableWrapper::EmberTableComponent
					@rowSelectionCallback =	{{this.rowSelectionCallback}}
					@resetSelection 			= {{this.resetSelection}}
					@hasSelection 				= {{gt this.selectedRows.length 0}}
					@selectedRows 				= {{this.selectedRows}}
					@wrapperClass 				= "ember-table-wrapper"
					@loadingClass 				= ""
					@enableResize					= {{false}}
					@config								= {{hash module='test'}}
					@class								= "test-list-table"
					@columns							= {{this.columns}}
					@rows									= {{this.rows}}
					@tableSortType				= "dropdown"
					@sortDirection				= "asc"
					@sortBy								= "id"
					@sortColumns					= {{this.sortColumns}}
		 			@retainNavOnSelection={{true}}
					@meta = {{hash count=20}}
					@importText="import" 
					@showImportButton={{true}} 
					@importButtonAction={{this.importButtonAction}}
				/>
			`);

			assert.equal(this.element.querySelectorAll('.ember-table-wrapper .test-list-table.ember-table').length, 1,
				'Table exists as expected');
			assert.equal(this.element.querySelectorAll('.ember-table-wrapper .test-list-table.ember-table table thead tr th').length,
				mockColumns.length, 'Columns are of expected count=3');
			assert.equal(this.element.querySelectorAll('.ember-table-wrapper .test-list-table.ember-table table tbody tr').length,
				mockRows.length, 'Rows are of expected count=3');
			assert.equal(this.element.querySelectorAll('.ember-table-wrapper .column-customizer').length, 1,
				'Column customizer exists as expected');
			await click('.table-import-btn');
			assert.ok(this.importButtonAction.calledOnce, 'Import button action is called');
		});
	}
);
