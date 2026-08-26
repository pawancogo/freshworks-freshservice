import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-journeys/request-details/auto-refresh', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store');
    this.intl = this.owner.lookup('service:intl');
    this.journeyRequestDetailsRts = this.owner.lookup('service:sockets.journey-request-details-rts');
    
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
     <ModuleJourneys::RequestDetails::AutoRefresh
       @onAutoRefreshReload={{this.onAutoRefreshReload}}
     />`);
  }

  test('shows notification when there are request status updates from different actors', async function(assert) {
    assert.expect(2);

    // Mock request status updates
    this.journeyRequestDetailsRts.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.journeyRequestDetailsRts.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown');
    assert.dom('[data-test-id="notification-label"]').hasText(
      this.intl.t('fs.journeys.journey_requests.auto_refresh.request_update', { count: 1 }),
      'Notification shows correct message'
    );
  });

  test('shows notification when there are phase updates from different actors', async function(assert) {
    assert.expect(2);

    // Mock phase updates
    this.journeyRequestDetailsRts.phaseUpdates = [{
      isDifferentActor: true
    }];
    this.journeyRequestDetailsRts.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown');
    assert.dom('[data-test-id="notification-label"]').hasText(
      this.intl.t('fs.journeys.journey_requests.auto_refresh.phase_update', { count: 1 }),
      'Notification shows correct message'
    );
  });

  test('shows notification when there are activity updates from different actors', async function(assert) {
    assert.expect(2);

    // Mock activity updates
    this.journeyRequestDetailsRts.activityUpdates = [{
      isDifferentActor: true
    }];
    this.journeyRequestDetailsRts.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown');
    assert.dom('[data-test-id="notification-label"]').hasText(
      this.intl.t('fs.journeys.journey_requests.auto_refresh.activity_update', { count: 1 }),
      'Notification shows correct message'
    );
  });

  test('hides notification when hideNotification is called', async function(assert) {
    assert.expect(2);

    // Mock updates and show notification
    this.journeyRequestDetailsRts.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.journeyRequestDetailsRts.isPillVisible = true;

    await renderComponent();

    assert.dom('[data-test-id="notification-section"]').exists('Notification section is shown initially');

    // Click hide button
    await click('.refresh-notification-close');
    assert.dom('[data-test-id="notification-section"]').doesNotExist('Notification section is hidden');
  });

  test('triggers reload when auto refresh is clicked', async function(assert) {
    assert.expect(1);

    // Mock updates
    this.journeyRequestDetailsRts.requestStatusUpdates = [{
      isDifferentActor: true
    }];
    this.journeyRequestDetailsRts.isPillVisible = true;

    // Mock reload callback
    this.onAutoRefreshReload = () => {
      assert.ok(true, 'onAutoRefreshReload was called');
    };

    await renderComponent();
    await click('.refresh-icon');
  });
}); 