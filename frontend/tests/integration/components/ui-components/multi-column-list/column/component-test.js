import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { trimWhiteSpaces } from 'freshservice/tests/lib/utils';
import MultiColumnListPage from 'freshservice/tests/pages/components/ui-components/multi-column-list';


const TEST_COLUMN={
	name: 'teams',
	title: 'Teams',
	icon: 'people-team',
	isMultiSelect: false,
	rowIdProperty: 'id',
	rowTitleProperty: 'title',
	errorMessage: '',
	emptyMessage: '',
	loadingMessage: '',
	rows:[{
		id: 1,
		title: 'Team 1',
	},{
		id: 2,
		title: 'Team 2'
	}]
}

module('Integration | Component | ui-components/multi-column-list/column', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	function renderComponent(){
		return render(hbs`
				<UiComponents::MultiColumnList::column
					@column={{this.column}}
					@onRowSelect={{this.onRowSelect}}
				/>
			`);
	}

	hooks.beforeEach(function(){
		this.column = {...TEST_COLUMN};
		this.onRowSelect = ()=>{/*do nothing*/}
	});

  test('it should render expected column data', async function(assert) {
    await renderComponent();
		const column = MultiColumnListPage.columns[0];
		const rowsTitleArr = MultiColumnListPage.rows.map(row=>row.button.title);
		const expectedRowsTitle = this.column.rows.map(row=>row.title);
    assert.equal(column.title, this.column.title, 'should render column title');
    assert.ok(column.isIconVisible, 'should render column icon');
		assert.deepEqual(rowsTitleArr, expectedRowsTitle, 'should render expected rows');
  });

  test('it should render custom rows', async function(assert) {
		this.column.isCustomRow = true;
    await render(hbs`
					<UiComponents::MultiColumnList::column
						@column={{this.column}}
						@onRowSelect={{this.onRowSelect}}
					as |column|>
						<column.row>
							<p>Custom row</p>
						</column.row>
					</UiComponents::MultiColumnList::column>
				`);
		const column = MultiColumnListPage.columns[0];
		const rowHTML = trimWhiteSpaces(column.rowsHTML);
    assert.equal(rowHTML, '<p>Custom row</p> <p>Custom row</p>', 'should render custom rows');
  });

  test('it should highlight selected row and invoke onRowSelect callback on click', async function(assert) {
    const sinon = getSinonContext();
		sinon.stub(this, 'onRowSelect');
		await renderComponent();
		const row = MultiColumnListPage.rows[0];
		await row.button.click();
		const eventArg = this.onRowSelect.getCall(0).args[2];
    assert.ok(row.button.hasActiveClass, 'should highlight selected row');
    assert.ok(this.onRowSelect.calledWith(this.column, this.column.rows[0]), 'should invoke respective callback');
		assert.ok(eventArg instanceof MouseEvent, 'Event arg should be passed to the callback');
		assert.equal(eventArg.type, 'click', 'Click event should be passed to the callback');
  });

	test('it should invoke onRowSelect callback when multiselect row is clicked', async function(assert) {
		this.column.isMultiSelect = true;
		this.column.rowTitleProperty= 'isSelected';
    const sinon = getSinonContext();
		sinon.stub(this, 'onRowSelect');
		await renderComponent();
		const row = MultiColumnListPage.rows[0];
		await row.checkbox.input.click();
		const eventArg = this.onRowSelect.getCall(0).args[2];
    assert.ok(this.onRowSelect.calledWith(this.column, this.column.rows[0]), 'should invoke respective callback');
		assert.ok(eventArg instanceof Event, 'Event arg should be passed to the callback');
		assert.equal(eventArg.type, 'change', 'Change event should be passed to the callback');
		assert.ok(row.checkbox.input.isChecked, 'Should check the Row');
  });

	test('it should not render icon if not provided', async function(assert) {
		this.column.icon='';
		await renderComponent();
		const column = MultiColumnListPage.columns[0];
    assert.notOk(column.isIconVisible, 'should not render column icon');
  });

	test('it should show expected error message when showError is set to true', async function(assert) {
		this.column.showError=true;
		this.column.errorMessage='Unable to fetch teams';
		await renderComponent();
		const column = MultiColumnListPage.columns[0];
    assert.equal(column.errorMessage, this.column.errorMessage, 'should show expected error message');
  });

	test('it should show loader with expected loading message when isLoading is set to true', async function(assert) {
		this.column.isLoading=true;
		this.column.loadingMessage='fetching teams';
		await renderComponent();
		const column = MultiColumnListPage.columns[0];
    assert.equal(column.loadingMessage, this.column.loadingMessage, 'should show expected loading message');
  });

	test('it should add custom class to column container', async function(assert) {
		this.column.customClass = 'myCustomClass'
		await renderComponent();
		const column = MultiColumnListPage.columns[0];
    assert.equal(column.classList, 'column-container myCustomClass', 'should add custom class to column container');
  });

	test('it should show expected empty message when no rows found', async function(assert) {
		this.column.rows=[];
		this.column.emptyMessage='No teams found';
		await renderComponent();
		const column = MultiColumnListPage.columns[0];
    assert.equal(column.emptyMessage.text, this.column.emptyMessage, 'should show expected empty message');
  });
});
