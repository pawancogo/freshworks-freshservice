import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

module('Integration | Component | module-tickets/list/ember-table-components/state-cell', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
  });

  test('Should render cell with no data', async function(assert) {
    await render(hbs`<ModuleTickets::List::EmberTableComponents::StateCell />`);
    assert.equal(TableCells.statusCellText, '-');
  });

  test('Should render cell with correct states', async function(assert) {
    let states = [
      { id: 10, text: 'fs.tickets.friendly_status.customer_responded_overdue' }, // customer_responded_overdue
      { id: 11, text: 'fs.tickets.friendly_status.overdue' }, // overdue
      { id: 12, text: 'fs.tickets.friendly_status.new' }, // new
      { id: 27, text: 'fs.tickets.friendly_status.elapsed' }, // elapsed
      { id: 28, text: 'fs.tickets.friendly_status.customer_responded' } // overdue
    ]

    for(let i = 0; i < states.length; i++) {
      let state = states[i];
      let ticket = await this.store.findRecord('ticket', state.id);
      set(this, 'value', ticket.state);
      await render(hbs`<ModuleTickets::List::EmberTableComponents::StateCell @value={{this.value}} />`);
      assert.equal(TableCells.statusCellText, this.intl.t(state.text));
    }
  });
});
