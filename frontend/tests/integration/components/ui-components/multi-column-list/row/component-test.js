import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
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

module('Integration | Component | ui-components/multi-column-list/row', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	function renderComponent(){
		return render(hbs`
				<UiComponents::MultiColumnList::row
					@row={{this.row}}
					@column={{this.column}}
					@onRowSelect={{this.onRowSelect}}
					@activeRow={{this.activeRow}}
				/>
			`);
	}

	hooks.beforeEach(function(){
		this.column = {...TEST_COLUMN};
		this.row = this.column.rows[0];
		this.activeRow=this.row.id;
		this.onRowSelect = ()=>{/*do nothing*/}
	});

  test('it should render expected row title and title attribute for single select row', async function(assert) {
    await renderComponent();

    assert.equal(MultiColumnListPage.rows[0].button.title, this.row.title, 'Should render expected row title');
		assert.equal(MultiColumnListPage.rows[0].button.titleAttr, this.row.title, 'should render expected row title attribute');
  });

  test('it should highlight active row', async function(assert) {
    await renderComponent();
    assert.ok(MultiColumnListPage.rows[0].button.hasActiveClass, 'Should highlight active row');
  });

  test('it should not highlight non-active row', async function(assert) {
		this.activeRow = this.column.rows[1].id;
    await renderComponent();
    assert.notOk(MultiColumnListPage.rows[0].button.hasActiveClass, 'Should not highlight non-active row');
  });

	test('it should invoke callback when a single row is clicked', async function(assert) {
		const sinon = getSinonContext();
		sinon.stub(this, 'onRowSelect');
		await renderComponent();
		const row = MultiColumnListPage.rows[0];
		await row.button.click();
		const eventArg = this.onRowSelect.getCall(0).args[1];
    assert.ok(this.onRowSelect.calledWith(this.row), 'should invoke respective callback');
		assert.ok(eventArg instanceof MouseEvent, 'Event arg should be passed to the callback');
		assert.equal(eventArg.type, 'click', 'Change event should be passed to the callback');
  });

	test('it should render html string and have empty title attr if isRowTitleHTML is true', async function(assert) {
		this.row = {id: 1, title: '<span>Test</span>'};
		this.column.isRowTitleHTML=true;
    await renderComponent();
    assert.equal(MultiColumnListPage.rows[0].button.title, 'Test', 'should render row title html');
		assert.notOk(MultiColumnListPage.rows[0].button.titleAttr, 'should render empty title attr');
  });

	module('Multi-select row', function(hooks){
		hooks.beforeEach(function(){
			this.column.isMultiSelect = true;
			this.column.rowCheckedProperty = 'isChecked';
		});

		test('it should render expected row title and title attribute for multi-select row', async function(assert) {
			await renderComponent();
			assert.equal(MultiColumnListPage.rows[0].checkbox.title, this.row.title, 'Should render expected row title');
			assert.equal(MultiColumnListPage.rows[0].checkbox.titleAttr, this.row.title, 'should render expected row title attribute');
		});

		test('it should check multi-select row on click and invoke callback', async function(assert) {
			const sinon = getSinonContext();
			sinon.stub(this, 'onRowSelect');
			await renderComponent();
			const row = MultiColumnListPage.rows[0];
			assert.notOk(row.checkbox.input.isChecked, 'row should not be checked before click');
			await row.checkbox.input.click();
			const eventArg = this.onRowSelect.getCall(0).args[1];
			assert.ok(this.onRowSelect.calledWith(this.row), 'should invoke respective callback');
			assert.ok(eventArg instanceof Event, 'Event arg should be passed to the callback');
			assert.equal(eventArg.type, 'change', 'Change event should be passed to the callback');
			assert.ok(row.checkbox.input.isChecked, 'Should check the Row');
		});

		test('it should render html string and have empty title attr if isRowTitleHTML is true', async function(assert) {
			this.row = {id: 1, title: '<span>Test</span>'};
			this.column.isRowTitleHTML=true;
			await renderComponent();
			assert.equal(MultiColumnListPage.rows[0].checkbox.title, 'Test', 'should render row title html');
			assert.notOk(MultiColumnListPage.rows[0].checkbox.titleAttr, 'should render empty title attr');
		});
	})
});
