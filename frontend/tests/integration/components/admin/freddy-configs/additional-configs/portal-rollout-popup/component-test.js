import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import PortalRolloutPopupPage from 'freshservice/tests/pages/components/admin/freddy-configs/additional-configs/portal-rollout-popup';
import sinon from 'sinon';
import window from 'ember-window-mock';
import Service from '@ember/service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

// Mock fetch service
class MockFetchService extends Service {
  request() {
    return Promise.resolve();
  }
}

module('Integration | Component | admin/freddy-configs/additional-configs/portal-rollout-popup', function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function() {
    // Stub currentAccount service with proper structure
    stubCurrentAccount({
      portalId: 'test-portal-123',
      temp_features: ['mee_va_controlled_rollout']
    });

    // Register fetch service
    this.owner.register('service:fetch', MockFetchService);

    // Ensure currentAccount has overrideAccountAttribute for components that call it
    const currentAccount = this.owner.lookup('service:currentAccount');
    if (typeof currentAccount.overrideAccountAttribute !== 'function') {
      currentAccount.overrideAccountAttribute = function() {};
    }

    // Set up modal state tracking
    this.set('showModal', true);
    this.set('onCloseCalled', false);
    this.set('onClose', (value) => {
      this.set('onCloseCalled', true);
      this.set('showModal', value);
    });
  });

  test('should PUT config off, update account and dispatch event on close', async function (assert) {
    let fetchSpy = sinon.spy(this.owner.lookup('service:fetch'), 'request');
    const currentAccount = this.owner.lookup('service:currentAccount');
    if (typeof currentAccount.overrideAccountAttribute !== 'function') {
      currentAccount.overrideAccountAttribute = function() {};
    }
    let overrideSpy = sinon.spy(currentAccount, 'overrideAccountAttribute');
    let dispatchSpy = sinon.spy(window, 'dispatchEvent');

    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);
    assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be initially visible');

    await PortalRolloutPopupPage.closeButton.click();
    await settled();

    const expectedConfigUrl = `freddy-configs`;
    const expectedOptions = { method: 'PUT', body: { virtual_agent_portal: false } };
    assert.true(fetchSpy.calledOnce, 'fetch.request should be called once on close');
    assert.true(
      fetchSpy.calledWith(expectedConfigUrl, expectedOptions),
      'fetch.request should be called with freddy-configs and payload to disable portal'
    );

    assert.true(
      overrideSpy.calledWith('virtual_agent_portal_enabled', false),
      'currentAccount.overrideAccountAttribute should be called to sync local state'
    );

    assert.true(
      dispatchSpy.calledWith(sinon.match((evt) => evt && evt.type === 'freddyConfigRolloutToggle' && evt.detail?.configName === 'virtual_agent_portal' && evt.detail?.state === false)),
      'window.dispatchEvent should be called with freddyConfigRolloutToggle event and correct detail'
    );

    assert.true(this.onCloseCalled, 'onClose callback should be called to close modal');

    fetchSpy.restore();
    overrideSpy.restore();
    dispatchSpy.restore();
  });

  test('should display modal when isModalConfigUpdated is true', async function (assert) {
    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be visible');
    assert.true(PortalRolloutPopupPage.title.isVisible, 'Modal title should be visible');
    assert.true(PortalRolloutPopupPage.description.isVisible, 'Modal description should be visible');
  });

  test('should display both action buttons in modal', async function (assert) {
    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    assert.true(PortalRolloutPopupPage.specificTestUsersButton.isVisible, 'Specific test users button should be visible');
    assert.true(PortalRolloutPopupPage.everyoneOrganizationButton.isVisible, 'Everyone in organization button should be visible');
  });

  test('should display close button and modal elements', async function (assert) {
    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    assert.true(PortalRolloutPopupPage.closeButton.isVisible, 'Close button should be visible');
    assert.true(PortalRolloutPopupPage.supportPortalImage.isVisible, 'Support portal image should be visible');
  });

  test('should close modal when close button is clicked', async function (assert) {
    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be initially visible');

    await PortalRolloutPopupPage.closeButton.click();

    assert.false(PortalRolloutPopupPage.modal.isVisible, 'Modal should be hidden after close button click');
  });

  test('should close modal when clicking outside modal', async function (assert) {
    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be initially visible');

    await PortalRolloutPopupPage.modalBackdrop.click();

    assert.false(PortalRolloutPopupPage.modal.isVisible, 'Modal should be hidden after clicking outside');
  });

  test('should redirect to portals and call onClose when specific test users button is clicked', async function (assert) {
    let openedUrl;

    // Mock window.open
    const originalOpen = window.open;
    window.open = function(url) {
      openedUrl = url;
      return {};
    };

    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    // Verify modal is initially visible
    assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be initially visible');

    await PortalRolloutPopupPage.specificTestUsersButton.click();

    const expectedUrl = `${window.location.origin}/itil/portals`;
    assert.equal(openedUrl, expectedUrl, 'window.open should be called with correct portal URL');
    assert.true(this.onCloseCalled, 'onClose callback should be called');

    // Restore original window.open
    window.open = originalOpen;
  });

  test('should make fetch call and call onClose when everyone organization button is clicked', async function (assert) {
    // Create a spy for the fetch service
    let fetchSpy = sinon.spy(this.owner.lookup('service:fetch'), 'request');

    await render(hbs`
      <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
        @isModalConfigUpdated={{this.showModal}}
        @onClose={{this.onClose}}
      />
    `);

    // Verify modal is initially visible
    assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be initially visible');

    // Test that clicking the button makes the fetch call
    await PortalRolloutPopupPage.everyoneOrganizationButton.click();

    const expectedLaunchUrl = `/itil/portals/test-portal-123/va/launch`;
    const expectedOptions = { method: 'POST' };

    // Test the fetch call was made correctly
    assert.true(fetchSpy.calledOnce, 'fetch.request should be called once');
    assert.true(fetchSpy.calledWith(expectedLaunchUrl, expectedOptions, true),
      'fetch.request should be called with correct launch URL, POST options, and isPublicUrl=true');

    // Verify onClose callback was called with false (this happens in the .then() callback)
    assert.true(this.onCloseCalled, 'onClose callback should be called after fetch resolves');
  });

  module('Temp Feature Flag Tests', function() {
    test('should display modal when mee_va_controlled_rollout temp feature is enabled', async function (assert) {
      // Feature is already enabled in beforeEach via temp_features array
      await render(hbs`
        <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
          @isModalConfigUpdated={{this.showModal}}
          @onClose={{this.onClose}}
        />
      `);

      assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be visible when temp feature is enabled');
      assert.true(PortalRolloutPopupPage.title.isVisible, 'Modal title should be visible');
      assert.true(PortalRolloutPopupPage.description.isVisible, 'Modal description should be visible');
      assert.true(PortalRolloutPopupPage.specificTestUsersButton.isVisible, 'Specific test users button should be visible');
      assert.true(PortalRolloutPopupPage.everyoneOrganizationButton.isVisible, 'Everyone organization button should be visible');
    });

    test('should not display modal when mee_va_controlled_rollout temp feature is disabled', async function (assert) {
      // Override currentAccount to not include the temp feature
      stubCurrentAccount({
        portalId: 'test-portal-123',
        temp_features: [] // Exclude mee_va_controlled_rollout
      });

      await render(hbs`
        <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
          @isModalConfigUpdated={{this.showModal}}
          @onClose={{this.onClose}}
        />
      `);

      assert.false(PortalRolloutPopupPage.modal.isVisible, 'Modal should not be visible when temp feature is disabled');
      assert.false(PortalRolloutPopupPage.specificTestUsersButton.isVisible, 'Specific test users button should not be visible');
      assert.false(PortalRolloutPopupPage.everyoneOrganizationButton.isVisible, 'Everyone organization button should not be visible');
      assert.false(PortalRolloutPopupPage.closeButton.isVisible, 'Close button should not be visible');
    });

    test('should verify shouldShowPopup getter works correctly', async function (assert) {
      await render(hbs`
        <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
          @isModalConfigUpdated={{this.showModal}}
          @onClose={{this.onClose}}
        />
      `);

      // Modal should be visible since temp feature is enabled
      assert.true(PortalRolloutPopupPage.modal.isVisible, 'Modal should be visible when temp feature is enabled');

      // Verify that the currentAccount service has the temp feature
      const currentAccount = this.owner.lookup('service:currentAccount');
      assert.true(currentAccount.hasTempFeature('mee_va_controlled_rollout'),
        'currentAccount should have mee_va_controlled_rollout temp feature');
    });

    test('should handle empty temp_features array', async function (assert) {
      // Override currentAccount with empty temp_features
      stubCurrentAccount({
        portalId: 'test-portal-123',
        temp_features: []
      });

      await render(hbs`
        <Admin::FreddyConfigs::AdditionalConfigs::PortalRolloutPopup
          @isModalConfigUpdated={{this.showModal}}
          @onClose={{this.onClose}}
        />
      `);

      assert.false(PortalRolloutPopupPage.modal.isVisible, 'Modal should not be visible when temp_features is empty');

      const currentAccount = this.owner.lookup('service:currentAccount');
      assert.false(currentAccount.hasTempFeature('mee_va_controlled_rollout'),
        'currentAccount should not have mee_va_controlled_rollout when temp_features is empty');
    });
  });
});
