import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';
import RTS from 'freshservice/tests/pages/components/app-components/tcpr-common/auto-refresh';

const MOCK_DATA = {
  module: 'change',
  id: '1'
}

async function renderComponent() {
  await render(hbs`
    <AppComponents::TcprCommon::Details::AutoRefresh @onAutoRefreshReload={{this.refreshModel}} />`
  );
}

module('Integration | Component | app-components/tcpr-common/details/auto-refresh', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks, {
    fs: {
      tcpr_common: {
        details: {
          auto_refresh: {
            update: "<b>{count}</b> {count, plural, one {Update} other {Updates}}",
            conversation: "<b>{count}</b> {count, plural, one {New conversation} other {New conversations}}"
          }
        }
      }
    }
  });

  hooks.beforeEach(async function () {
    set(this, 'refreshModel', () => {});

    const rtsSetup = this.owner.factoryFor('service:sockets.tcpr-details-rts-setup');
    this.service = rtsSetup.create();
    this.service.rtsHandler.setContext(MOCK_DATA.module, MOCK_DATA.id);
  });

  test('Should render rts notification for different payloads', async function(assert) {
    let keys = [
      ['workspace_agent_group_update', 3],
      ['note_create', 1],
      ['task_create', 1],
      ['associate_asset', 1],
      ['asdociate_association', 1],
      ['approval_create', 1],
      ['entity_update', 6],
      ['system_task_create', 1]
    ];
    let store = this.owner.lookup('service:store');

    this.server.create('change');
    stubCurrentUser({ privileges: ['view_changes'], scoped_privileges: { 0: ['view_changes'] } });

    await store.findRecord('change', 1, { include : 'requester'});
    assert.expect(keys.length * 3 + 2);
    
    for(let i = 0; i < keys.length; i++) {
      this.service.rtsHandler.resetUpdates();
      this.service.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS[keys[i][0]]);
      await renderComponent();
      await assert.ok(RTS.notificationVisible);
      await assert.equal(RTS.notificationCount(), keys[i][1]);
      await RTS.closeNotification();
      await assert.notOk(RTS.notificationVisible);
    }

    this.service.rtsHandler.resetUpdates();
    this.service.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS['update_on_different_ticket']);
    await assert.notOk(RTS.notificationVisible, 'RTS is not visible if the user updates on different ticket');

    this.service.rtsHandler.resetUpdates();
    this.service.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS['no_model_changes']);
    await assert.notOk(RTS.notificationVisible, 'RTS is not visible if there is no model changes');
  });
});
