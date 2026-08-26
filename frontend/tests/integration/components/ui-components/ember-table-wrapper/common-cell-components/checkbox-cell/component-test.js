import sinon from 'sinon';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

module('Integration | Component | ui-components/ember-table-wrapper/common-cell-components/checkbox-cell', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
  });

  test('Should render checkbox cell component', async function(assert) {
    let ticket = await this.store.findRecord('ticket', 12);
    let tickets = await this.store.findAll('ticket');

    setProperties(this, {
      disabled: false,
      indeterminate: false,
      row: ticket,
      selectRow: sinon.spy(),
      selectedRows: tickets
    });

    await render(hbs`<UiComponents::EmberTableWrapper::CommonCellComponents::CheckboxCell @disabled={{this.disabled}} @indeterminate={{this.indeterminate}} @row={{this.row}} @selectedRows={{this.selectedRows}} @selectRow={{this.selectRow}} />`);
    assert.ok(TableCells.selectRowCheckBoxExists);
    assert.ok(TableCells.selectRowCheckBoxIsChecked);

    set(this, 'disabled', true);
    await render(hbs`<UiComponents::EmberTableWrapper::CommonCellComponents::CheckboxCell @disabled={{this.disabled}} @indeterminate={{this.indeterminate}} @row={{this.row}} @selectedRows={{this.selectedRows}} @selectRow={{this.selectRow}} />`);
    assert.notOk(TableCells.selectRowCheckBoxIsChecked);

		ticket.set('canSelect', false);
		set(this, 'row', ticket);
		await render(hbs`<UiComponents::EmberTableWrapper::CommonCellComponents::CheckboxCell @disabled={{this.disabled}} @indeterminate={{this.indeterminate}} @row={{this.row}} @selectedRows={{this.selectedRows}} @selectRow={{this.selectRow}} />`);
    assert.ok(TableCells.selectRowCheckBoxIsDisabled);
  });
});
