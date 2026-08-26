import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-journeys/requests/list/auto-refresh', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store');
    this.intl = this.owner.lookup('service:intl');
    this.rtsInstance = this.owner.lookup('service:sockets.journey-requests-list-rts');
    this.sinon = getSinonContext();
    // Create test data
    let user = this.server.create('user');
    const journeyRequest = this.server.create('journey-request', {
      title: "Test Journey Request",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.displayId);
  });

  async function renderComponent() {
    await render(hbs`
     <ModuleJourneys::Requests::List::AutoRefresh
       @onAutoRefreshReload={{this.onAutoRefreshReload}}
     />`);
  }

  test('shows notification when there are request status updates from different actors', async function(assert) {
    assert.expect(2);

    // Mock request status updates
    this.rtsInstance.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.rtsInstance.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown');
    assert.dom('[data-test-id="notification-label"]').hasText(
      this.intl.t('fs.journeys.journey_requests.auto_refresh.request_update', { count: 1 }),
      'Notification shows correct message'
    );
  });

  test('does not show notification when updates are from same actor', async function(assert) {
    assert.expect(1);

    // Mock request status updates from same actor
    this.rtsInstance.requestStatusUpdates = [{
      isDifferentActor: false
    }];
    this.rtsInstance.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').doesNotExist('Notification section is not shown');
  });

  test('hides notification when hideNotification is called', async function(assert) {
    assert.expect(2);

    // Mock updates and show notification
    this.rtsInstance.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.rtsInstance.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown initially');

    // Click hide button
    await click('.refresh-notification-close');
    assert.dom('[data-test-id="notification-section"]').doesNotExist('Notification section is hidden');
  });

  test('triggers reload when auto refresh is clicked', async function(assert) {
    assert.expect(1);

    // Mock updates
    this.rtsInstance.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.rtsInstance.isPillVisible = true;

    // Mock reload callback
    this.onAutoRefreshReload = () => {
      assert.ok(true, 'onAutoRefreshReload was called');
    };

    await renderComponent();
    await click('.refresh-icon');
  });

  test('destroys RTS connection on component destruction', async function(assert) {
    assert.expect(2);

    const closeRTSConnectionSpy = this.sinon.spy(this.rtsInstance, 'closeRTSConnection');

    this.rtsInstance.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.rtsInstance.isPillVisible = true;

    await renderComponent();
    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown');

    // Destroy the component by removing it from the DOM
    await render(hbs``);

    assert.ok(closeRTSConnectionSpy.calledOnce, 'RTS connection is closed on component destruction');
  });
}); 