import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { trimWhiteSpaces } from 'freshservice/tests/lib/utils';
import MultiColumnListPage from 'freshservice/tests/pages/components/ui-components/multi-column-list';

const TEST_COLUMNS=[{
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
		title: 'Team 1'
	},{
		id: 2,
		title: 'Team 2'
	}]
}, {
	name: 'channels',
	title: 'Channels',
	icon: 'chat-outline',
	isMultiSelect: true,
	rowIdProperty: 'id',
	rowTitleProperty: 'title',
	rowCheckedProperty: 'isChecked',
	errorMessage: '',
	emptyMessage: '',
	loadingMessage: '',
	rows:[{
		id: 1,
		title: 'Channel 1',
		isChecked: false
	},{
		id: 2,
		title: 'Channel 2',
		isChecked: true
	}]
}]
module('Integration | Component | ui-components/multi-column-list', function(hooks) {
  setupRenderingTest(hooks);

	function renderComponent(){
		return render(hbs`
					<UiComponents::MultiColumnList
							@title={{this.title}}
							@columnsList = {{this.columnsList}}
							@onRowSelect={{this.onRowSelect}}
				/>
			`);
	}

	hooks.beforeEach(function(){
		this.title = 'Multi column component title'
		this.columnsList = [...TEST_COLUMNS];
		this.onRowSelect = ()=>{/*do nothing*/}
	});

  test('it should render component title', async function(assert) {
		await renderComponent();
    assert.equal(MultiColumnListPage.titleText, this.title, 'Should render expected component title');
  });

  test('it should render expected columns', async function(assert) {
		await renderComponent();
		const columnsTitleArr = MultiColumnListPage.columns.map(column=>column.title);
		const expectedColumnTitles = this.columnsList.map(column=>column.title);
    assert.deepEqual(columnsTitleArr, expectedColumnTitles, 'Should render expected column titles');
  });

	test('it should render custom footer', async function(assert) {
		await render(hbs`
			<UiComponents::MultiColumnList
					@title={{this.title}}
					@columnsList = {{this.columnsList}}
					@onRowSelect={{this.onRowSelect}}
			as |column|>
				<column.footer>
					<p>Custom footer</p>
				</column.footer>
			</UiComponents::MultiColumnList>
		`);
    assert.equal(MultiColumnListPage.footerHTML(), '<p>Custom footer</p>', 'Should render custom footer');
  });

	test('it should render custom rows for a specific column', async function(assert) {
		this.columnsList[0].isCustomRow = true; //custom row for teams column

		await render(hbs`
			<UiComponents::MultiColumnList
					@title={{this.title}}
					@columnsList = {{this.columnsList}}
					@onRowSelect={{this.onRowSelect}}
			as |column|>
				<column.row>
					<p>Custom row</p>
				</column.row>
			</UiComponents::MultiColumnList>
		`);
		const teamsColumn = MultiColumnListPage.columns.findOneBy('title', 'Teams');
		const rowsHTML = trimWhiteSpaces(teamsColumn.rowsHTML);
    assert.equal(rowsHTML, '<p>Custom row</p> <p>Custom row</p>', 'Should render custom rows for teams column');
  });

	test('it should not render custom row if isCustomRow attribute is not true', async function(assert) {
		this.columnsList[0].isCustomRow = false;
		await render(hbs`
			<UiComponents::MultiColumnList
					@title={{this.title}}
					@columnsList = {{this.columnsList}}
					@onRowSelect={{this.onRowSelect}}
			as |column|>
				<column.row>
					<p>Custom row</p>
				</column.row>
			</UiComponents::MultiColumnList>
		`);
		const teamsColumn = MultiColumnListPage.columns.findOneBy('title', 'Teams');
		const rowsHTML = trimWhiteSpaces(teamsColumn.rowsHTML);
    assert.notEqual(rowsHTML, '<p>Custom row</p> <p>Custom row</p>', 'Should not render custom rows for teams column');
  });

	test('it should render different custom rows for different columns', async function(assert) {
		this.columnsList = this.columnsList.map(column=>{
			column.isCustomRow = true;
			return column;
		}); //custom rows for all columns

		await render(hbs`
			<UiComponents::MultiColumnList
					@title={{this.title}}
					@columnsList = {{this.columnsList}}
					@onRowSelect={{this.onRowSelect}}
			as |column|>
				<column.row as |args|>
					{{#if (eq args.column.name 'teams')}}
						<p>Custom row for Teams</p>
					{{else}}
						<p>Custom row for Channels</p>
					{{/if}}
				</column.row>
			</UiComponents::MultiColumnList>
		`);
		const teamsColumn = MultiColumnListPage.columns.findOneBy('title', 'Teams');
		const channelsColumn = MultiColumnListPage.columns.findOneBy('title', 'Channels');
		const teamsRowsHTML = trimWhiteSpaces(teamsColumn.rowsHTML);
		const channelsRowsHTML = trimWhiteSpaces(channelsColumn.rowsHTML);
    assert.equal(teamsRowsHTML, '<p>Custom row for Teams</p> <p>Custom row for Teams</p>', 'Should render custom rows for teams column');
    assert.equal(channelsRowsHTML, '<p>Custom row for Channels</p> <p>Custom row for Channels</p>', 'Should render custom rows for channels column');
  });
});
