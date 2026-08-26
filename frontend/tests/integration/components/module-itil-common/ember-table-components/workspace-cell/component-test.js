import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import Tickets from 'freshservice/mirage/fixtures/tickets';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

const MOCK_DATA = {
  ticketId: 12,
  workspaceId: 8
}

module('Integration | Component | module-itil-common/ember-table-components/workspace-cell', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
  });

  test('Should render workspace cell', async function(assert) {
    await this.store.findAll('workspace');
    let workspace = await this.store.peekRecord('workspace', MOCK_DATA.workspaceId);

    this.server.get(`/api/_/tickets/${MOCK_DATA.ticketId}`, () => ({ ticket: { ...Tickets[0], workspace_id: MOCK_DATA.workspaceId } }));

    set(this, 'row', await this.store.findRecord('ticket', MOCK_DATA.ticketId));

    set(this, 'options', {module: 'ticket'});

    await render(hbs`<ModuleItilCommon::EmberTableComponents::WorkspaceCell @options={{this.options}} @row={{this.row}}/>`);

    assert.equal(TableCells.workspaceName, workspace.name);
  });

  test('MSP_ENV: Should render workspace cell', async function(assert) {
    await this.store.findAll('workspace');
    let workspace = await this.store.peekRecord('workspace', MOCK_DATA.workspaceId);

    this.server.get(`/api/_/tickets/${MOCK_DATA.ticketId}`, () => ({ ticket: { ...Tickets[0], workspace_id: MOCK_DATA.workspaceId } }));

    set(this, 'row', await this.store.findRecord('ticket', MOCK_DATA.ticketId));

    set(this, 'options', {module: 'ticket'});

    await render(hbs`<ModuleItilCommon::EmberTableComponents::WorkspaceCell @options={{this.options}} @row={{this.row}}/>`);

    assert.equal(TableCells.workspaceName, workspace.name);
  });
});
