import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { JOURNEY_REQUEST_CHANNELS } from 'freshservice/constants/module-journeys';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Service | sockets/journey-request-details-rts', function(hooks) {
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
    this.service = this.owner.lookup('service:sockets/journey-request-details-rts');
    this.service._socketActionsRts = this.mockSocketActionsRts;
  });

  test('it exists', function(assert) {
    assert.ok(this.service);
  });

  test('channels returns correct channel options', function(assert) {
    const journeyRequestDisplayId = '123';
    const channelOptions = this.service.channels(journeyRequestDisplayId);

    assert.equal(
      channelOptions.channelName,
      `${JOURNEY_REQUEST_CHANNELS.detailViewChannel}${journeyRequestDisplayId}`,
      'Channel name is correctly formatted'
    );
    assert.equal(
      channelOptions.options.opt,
      513,
      'Channel option type is correct'
    );
    assert.ok(
      channelOptions.options.messageHandler,
      'Message handler is defined'
    );
  });

  test('initializeRTSConnection sets up references and fetches account info', function(assert) {
    const journeyRequestDisplayId = '123';
    this.service.initializeRTSConnection(journeyRequestDisplayId);

    assert.ok(
      this.service._socketActionsRts,
      'fetchRTSAccountInfo was initialized'
    );
  });

  test('updateJourneyRequestNotification handles request updates', function(assert) {
    const payload = {
      model: 'journeyrequest',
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

  test('updateJourneyRequestNotification handles phase updates', function(assert) {
    const payload = {
      model: 'journeyrequestphase',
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
      this.service.phaseUpdates.length,
      1,
      'Phase update was added'
    );
    assert.true(
      this.service.isPillVisible,
      'Notification pill is visible'
    );
  });

  test('updateJourneyRequestNotification handles activity updates', function(assert) {
    const payload = {
      model: 'journeyrequestactivity',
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
      this.service.activityUpdates.length,
      1,
      'Activity update was added'
    );
    assert.true(
      this.service.isPillVisible,
      'Notification pill is visible'
    );
  });

  test('resetUpdates clears all updates and notification state', function(assert) {
    // Set up some initial state
    this.service.requestStatusUpdates = [{ id: 1 }];
    this.service.phaseUpdates = [{ id: 2 }];
    this.service.activityUpdates = [{ id: 3 }];
    this.service.isPillVisible = true;
    this.service.phasesUpdated = true;
    this.service.activitiesUpdated = true;

    this.service.resetUpdates();

    assert.deepEqual(this.service.requestStatusUpdates, [], 'Request status updates cleared');
    assert.deepEqual(this.service.phaseUpdates, [], 'Phase updates cleared');
    assert.deepEqual(this.service.activityUpdates, [], 'Activity updates cleared');
    assert.false(this.service.isPillVisible, 'Notification pill hidden');
    assert.false(this.service.phasesUpdated, 'Phases updated flag reset');
    assert.false(this.service.activitiesUpdated, 'Activities updated flag reset');
  });

  test('closeRTSConnection unsubscribes from channels and cleans up', function(assert) {
    this.service.closeRTSConnection(true);

    assert.ok(
      this.mockSocketActionsRts.unsubscribeChannels.calledWith(true, {}),
      'unsubscribeChannels was called with correct arguments'
    );
    assert.equal(
      this.service._socketActionsRts,
      null,
      'Socket actions reference was cleared'
    );
  });

  test('hideNotification sets isPillVisible to false', function(assert) {
    this.service.isPillVisible = true;
    this.service.hideNotification();
    assert.false(this.service.isPillVisible, 'Notification pill is hidden');
  });

  test('setEntityReloadState updates reload flags', function(assert) {
    this.service.setEntityReloadState(true, false);
    assert.true(this.service.reloadPhases, 'Reload phases flag is set');
    assert.false(this.service.reloadActivities, 'Reload activities flag is set');
  });
}); 