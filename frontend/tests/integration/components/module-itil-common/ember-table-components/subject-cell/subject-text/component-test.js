import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

module('Integration | Component | module-itil-common/ember-table-components/subject-cell/subject-text', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
  });

  test('Should render cell with subject text cell', async function(assert) {
    stubCurrentUser({ isAdmin: true, preferences: { ticket_ui_preference: 'table' } });

    let ticket = await this.store.findRecord('ticket', 12);

    setProperties(this, {
      row: ticket,
      // isAutoUpdated?
      value: ticket.subject,
      options: {
        module: 'ticket',
        isColumnResizing: false
      },
      textSuffix: 'INC',
      moduleUiPref: 'table'
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::SubjectCell::SubjectText @row={{this.row}} @value={{this.value}} @options={{this.options}} @textSuffix={{this.textSuffix}} />`);
    assert.equal(TableCells.refreshIconExists, 1);
    assert.equal(TableCells.subjectCellText, `${ticket.subject} INC ...`);

    set(this, 'options.module', 'change');
    await render(hbs`<ModuleItilCommon::EmberTableComponents::SubjectCell::SubjectText @row={{this.row}} @value={{this.value}} @options={{this.options}} @textSuffix={{this.textSuffix}} />`);
    assert.equal(TableCells.refreshIconExists, 0);
  });
});
