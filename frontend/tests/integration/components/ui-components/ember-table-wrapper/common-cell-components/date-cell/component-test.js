import moment from 'moment';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

let MOCK_DATA = [
  {
    value: moment().format('YYYY-MM-DD'),
    expectedValue: moment().format('DD MMM, YYYY'),
    column: { dateOnly: true }
  },
  {
    value: moment().startOf('day').format(), // iso date check but output will be different, so using alternateValue
    expectedValue: moment().startOf('day').format('DD MMM, YYYY h:mm A'),
    column: { dateOnly: false } 
  },
  {
    value: moment().format('YYYY-MM-DD'),
    expectedValue: moment().startOf('day').format('DD MMM, YYYY h:mm A'),
    column: { dateOnly: false }
  },
  {
    value: undefined,
    expectedValue: '-',
    column: { dateOnly: true }
  },
]

module('Integration | Component | ui-components/ember-table-wrapper/common-cell-components/date-cell', function(hooks) {
  setupRenderingTest(hooks);

  test('Should render date cell', async function(assert) {
    for(let i = 0; i < MOCK_DATA.length; i++) {
      let data = MOCK_DATA[i];
      setProperties(this, data);
      await render(hbs`<UiComponents::EmberTableWrapper::CommonCellComponents::DateCell @value={{this.value}} @column={{this.column}} />`); 
      assert.equal(TableCells.dateCellText, data.expectedValue);
    }
  });
});
