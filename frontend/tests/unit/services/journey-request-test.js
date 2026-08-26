import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

module('Unit | Service | journey-request', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.service = this.owner.lookup('service:journey-request');
    this.intl = this.owner.lookup('service:intl');
    this.router = this.owner.lookup('service:router');
    this.sinon = getSinonContext();
  });

  test('initial privilege states are false', function(assert) {
    assert.false(this.service.canViewRequest, 'canViewRequest should be false initially');
    assert.false(this.service.canEditRequest, 'canEditRequest should be false initially');
    assert.false(this.service.canCancelRequest, 'canCancelRequest should be false initially');
    assert.false(this.service.canDeleteRequest, 'canDeleteRequest should be false initially');
  });

  test('sets privileges correctly when all privileges are provided', function(assert) {
    const privileges = [
      JOURNEY_REQUEST_PRIVILEGES.VIEW,
      JOURNEY_REQUEST_PRIVILEGES.EDIT,
      JOURNEY_REQUEST_PRIVILEGES.CANCEL,
      JOURNEY_REQUEST_PRIVILEGES.DELETE
    ];

    this.service.initializePrivileges(privileges);

    assert.true(this.service.canViewRequest, 'canViewRequest should be true');
    assert.true(this.service.canEditRequest, 'canEditRequest should be true');
    assert.true(this.service.canCancelRequest, 'canCancelRequest should be true');
    assert.true(this.service.canDeleteRequest, 'canDeleteRequest should be true');
  });

  test('resets all privileges to false', function(assert) {
    // First set some privileges to true
    this.service.canViewRequest = true;
    this.service.canEditRequest = true;
    this.service.canCancelRequest = true;
    this.service.canDeleteRequest = true;

    // Verify they are true
    assert.true(this.service.canViewRequest, 'canViewRequest should be true before reset');
    assert.true(this.service.canEditRequest, 'canEditRequest should be true before reset');
    assert.true(this.service.canCancelRequest, 'canCancelRequest should be true before reset');
    assert.true(this.service.canDeleteRequest, 'canDeleteRequest should be true before reset');

    // Reset privileges
    this.service.resetPrivileges();

    // Verify they are all false
    assert.false(this.service.canViewRequest, 'canViewRequest should be false after reset');
    assert.false(this.service.canEditRequest, 'canEditRequest should be false after reset');
    assert.false(this.service.canCancelRequest, 'canCancelRequest should be false after reset');
    assert.false(this.service.canDeleteRequest, 'canDeleteRequest should be false after reset');
  });

  test('returns true when payload code matches FEATURE_DOWNGRADE_CODE', function(assert) {
    const payload = { code: FEATURE_DOWNGRADE_CODE };

    const result = this.service._checkIfFeatureIsRemoved(payload);

    assert.true(result, 'should return true when code matches FEATURE_DOWNGRADE_CODE');
  });

  test('returns false when payload code does not match FEATURE_DOWNGRADE_CODE', function(assert) {
    const payload = { code: 'some_other_code' };

    const result = this.service._checkIfFeatureIsRemoved(payload);

    assert.false(result, 'should return false when code does not match FEATURE_DOWNGRADE_CODE');
  });

  test('redirects to dashboard and shows flash message when feature is removed and showFlashMessage is true', async function(assert) {
    const payload = { code: FEATURE_DOWNGRADE_CODE };
    const showFlashMessage = true;

    const errorFlash = spyFlashMessage('danger');
    const transitionToSpy = this.sinon.spy();
    this.sinon.stub(this.router, 'transitionTo').value(transitionToSpy);
    await this.service.redirectToDashboardIfFeatureIsRemoved.perform(payload, showFlashMessage);

    assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.require_feature', { feature: this.intl.t('fs.modules.journeys') })), 'should show flash message');
    assert.ok(this.router.transitionTo.calledOnce, 'should redirect to dashboard');
  });

  test('does not redirect when feature is not removed', async function(assert) {
    const payload = { code: 'some_other_code' };
    const showFlashMessage = false;

    const errorFlash = spyFlashMessage('danger');

    await this.service.redirectToDashboardIfFeatureIsRemoved.perform(payload, showFlashMessage);

    assert.ok(errorFlash.notCalled, 'should not show flash message when feature is not removed');
  });

});
