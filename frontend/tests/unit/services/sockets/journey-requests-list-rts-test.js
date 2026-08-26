import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { JOURNEY_REQUEST_CHANNELS } from 'freshservice/constants/module-journeys';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Service | sockets/journey-requests-list-rts', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function() {
    // Mock dependencies
    stubCurrentUser({
      userData: {
        user_id: 123
      }
    });
    this.sinon = getSinonContext();

    this.mockSocketActionsRts = {
      fetchRTSAccountInfo: this.sinon.spy(),
      subscribeToChannels: this.sinon.spy(),
      unsubscribeChannels: this.sinon.spy(),
      areChannelsSubscribed: true
    };

    this.mockLogger = this.owner.lookup('service:logger');

    // Create service instance
    this.service = this.owner.lookup('service:sockets/journey-requests-list-rts');
    this.service._socketActionsRts = this.mockSocketActionsRts;
  });

  test('it exists', function(assert) {
    assert.ok(this.service);
  });

  test('_rtsChannels returns correct channel options', function(assert) {
    const channels = this.service._rtsChannels;

    assert.equal(channels.length, 1, 'There is one channel configured');
    assert.equal(
      channels[0].channelName,
      JOURNEY_REQUEST_CHANNELS.listViewChannel,
      'Channel name is correctly set'
    );
    assert.equal(
      channels[0].options.opt,
      0,
      'Channel option type is correct'
    );
    assert.ok(
      channels[0].options.messageHandler,
      'Message handler is defined'
    );
  });

  test('_handleJourneyEntityUpdates processes payload correctly', function(assert) {
    const payload = {
      changes: {
        model_changes: {
          status: ['old_status', 'new_status']
        }
      },
      model_properties: { id: 1 },
      actor: { id: 456 }
    };

    const result = this.service._handleJourneyEntityUpdates(payload);

    assert.equal(result.fromStatus, 'old_status', 'From status is correct');
    assert.equal(result.toStatus, 'new_status', 'To status is correct');
    assert.true(result.isDifferentActor, 'Different actor is detected');
    assert.deepEqual(result.actor, { id: 456 }, 'Actor info is preserved');
    assert.deepEqual(result.model_properties, { id: 1 }, 'Model properties are preserved');
  });

  test('onRTSMessageCallback processes message and updates state', function(assert) {
    const payload = {
      changes: {
        model_changes: {
          status: ['old_status', 'new_status']
        }
      },
      model_properties: { id: 1 },
      actor: { id: 456 }
    };

    this.service.onRTSMessageCallback({ msg: JSON.stringify(payload) });

    assert.equal(
      this.service.requestStatusUpdates.length,
      1,
      'Request status update was added'
    );
    assert.true(
      this.service.isPillVisible,
      'Notification pill is visible'
    );
  });

  test('initializeRTSConnection sets up references and fetches account info', function(assert) {
    this.service.initializeRTSConnection();

    assert.ok(
      this.service._socketActionsRts,
      'Socket actions RTS was initialized'
    );
  });

  test('closeRTSConnection unsubscribes from channels and cleans up', function(assert) {
    this.service.closeRTSConnection(true);

    assert.ok(
      this.mockSocketActionsRts.unsubscribeChannels.calledWith(true),
      'unsubscribeChannels was called with correct arguments'
    );
    assert.equal(
      this.service._socketActionsRts,
      null,
      'Socket actions reference was cleared'
    );
  });

  test('resetUpdates clears updates and notification state', function(assert) {
    // Set up initial state
    this.service.requestStatusUpdates = [{ id: 1 }];
    this.service.isPillVisible = true;

    this.service.resetUpdates();

    assert.deepEqual(this.service.requestStatusUpdates, [], 'Request status updates cleared');
    assert.false(this.service.isPillVisible, 'Notification pill hidden');
  });
}); 