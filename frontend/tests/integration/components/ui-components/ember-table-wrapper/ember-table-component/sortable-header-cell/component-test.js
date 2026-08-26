import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

let MOCK_DATA = [
  { isSorted: false, isSortedAsc: undefined, isSortable: true, sortButton: true, className: 'canSort' },
  { isSorted: true, isSortedAsc: true, isSortable: false, sortButton: false, className: 'isAsc' },
  { isSorted: true, isSortedAsc: false, isSortable: false, sortButton: false, className: 'isDesc' }
];

module('Integration | Component | ui-components/ember-table-wrapper/ember-table-component/sortable-header-cell', function(hooks) {
  setupRenderingTest(hooks);

  test('Should render sortable header cell', async function(assert) {
    for(let i = 0; i < MOCK_DATA.length; i++) {
      let data = MOCK_DATA[i];
      set(this, 'columnMeta', data);
      await render(hbs`<UiComponents::EmberTableWrapper::EmberTableComponent::SortableHeaderCell @columnMeta={{this.columnMeta}} />`);
      assert.equal(TableCells.sortOrder[data.className], data.isSorted);
      assert.equal(TableCells.sortableExists, data.sortButton);
    }
  });
});
