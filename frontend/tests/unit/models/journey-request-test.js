import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { JOURNEY_ENTITY_STATUS_MAP, REQUEST_STATUS_LABEL_MAPPING } from 'freshservice/constants/module-journeys';

module('Unit | Model | journey-request', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function() {
    this.store = this.owner.lookup('service:store');
  });

  test('it exists', function(assert) {
    let model = this.store.createRecord('journey-request', {});
    assert.ok(model);
  });

  test('basic attributes are set correctly', function(assert) {
    let model = run(() => this.store.createRecord('journey-request', {
      journeyId: 123,
      journeyConfigId: 456,
      displayId: 789,
      humanDisplayId: 'REQ-789',
      title: 'Test Request',
      status: 'IN_PROGRESS',
      workspaceId: 1,
      ownerId: 100,
      groupId: 200
    }));

    assert.equal(model.journeyId, 123, 'journeyId is set correctly');
    assert.equal(model.journeyConfigId, 456, 'journeyConfigId is set correctly');
    assert.equal(model.displayId, 789, 'displayId is set correctly');
    assert.equal(model.humanDisplayId, 'REQ-789', 'humanDisplayId is set correctly');
    assert.equal(model.title, 'Test Request', 'title is set correctly');
    assert.equal(model.status, 'IN_PROGRESS', 'status is set correctly');
    assert.equal(model.workspaceId, 1, 'workspaceId is set correctly');
    assert.equal(model.ownerId, 100, 'ownerId is set correctly');
    assert.equal(model.groupId, 200, 'groupId is set correctly');
  });

  test('readOnly attributes are set correctly', function(assert) {
    let model = run(() => this.store.createRecord('journey-request', {
      createdAt: new Date('2024-01-01'),
      updatedAt: new Date('2024-01-02'),
      closedAt: new Date('2024-01-03')
    }));

    assert.ok(model.createdAt instanceof Date, 'createdAt is a Date object');
    assert.ok(model.updatedAt instanceof Date, 'updatedAt is a Date object');
    assert.ok(model.closedAt instanceof Date, 'closedAt is a Date object');
    assert.true(model.isEditable, 'isEditable defaults to true');
  });

  test('relationships are set correctly', function(assert) {
    let journeyType = this.store.createRecord('journey-type', { journeyTypeName: 'Test Type' });
    let group = this.store.createRecord('group', { name: 'Test Group' });
    let owner = this.store.createRecord('agent', { name: 'Test Owner' });
    let requester = this.store.createRecord('user', { name: 'Test Requester' });
    let requestedFor = this.store.createRecord('user', { name: 'Test Requested For' });

    let model = run(() => this.store.createRecord('journey-request', {
      journeyType,
      group,
      owner,
      requester,
      requestedFor
    }));

    assert.equal(model.journeyType, journeyType, 'journeyType relationship is set correctly');
    assert.equal(model.group, group, 'group relationship is set correctly');
    assert.equal(model.owner, owner, 'owner relationship is set correctly');
    assert.equal(model.requester, requester, 'requester relationship is set correctly');
    assert.equal(model.requestedFor, requestedFor, 'requestedFor relationship is set correctly');
  });

  test('statusLabelInfo returns correct info', function(assert) {
    let model = run(() => this.store.createRecord('journey-request', {
      status: 'IN_PROGRESS'
    }));

    const statusInfo = model.statusLabelInfo;
    assert.ok(statusInfo, 'statusLabelInfo is defined');
    assert.ok(statusInfo.type, 'statusLabelInfo has type');
    assert.ok(statusInfo.value, 'statusLabelInfo has value');
  });

  test('journeyTypeName returns correct name', function(assert) {
    let journeyType = this.store.createRecord('journey-type', { journeyTypeName: 'Test Type' });
    let model = run(() => this.store.createRecord('journey-request', {
      journeyType
    }));

    assert.equal(model.journeyTypeName, 'Test Type', 'journeyTypeName returns correct name');
  });

  test('statusText returns correct status display label', function(assert) {
    let model = run(() => this.store.createRecord('journey-request', {
      status: JOURNEY_ENTITY_STATUS_MAP.in_progress
    }));
    const statusLabel = model.statusText;
    assert.equal(statusLabel, this.intl.t(REQUEST_STATUS_LABEL_MAPPING.IN_PROGRESS), 'statusText returns correct status display label');
  });
}); 