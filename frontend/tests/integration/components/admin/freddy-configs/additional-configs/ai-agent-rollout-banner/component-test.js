import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import AiAgentRolloutBannerPage from 'freshservice/tests/pages/components/admin/freddy-configs/ai-agent-rollout-banner';
import Service from '@ember/service';
import { resolve, reject } from 'rsvp';

const STUB_ACCOUNT_WITH_BANNER = {
  portalId: 12345,
  virtual_agent_portal_enabled_enabled: true,
  portalTestingConfig: {
    testing_mode: true,
    enabled: true,
    testing_group: {
      users: [
        { id: 1, name: 'User 1' },
        { id: 2, name: 'User 2' }
      ],
      start_date: '2023-11-15T00:00:00Z'
    }
  }
};

const STUB_ACCOUNT_WITHOUT_BANNER = {
  portalId: 12345,
  virtual_agent_portal_enabled_enabled: false,
  portalTestingConfig: {
    testing_mode: false,
    enabled: false,
    testing_group: {
      users: [],
      start_date: null
    }
  }
};

const STUB_ACCOUNT_WITH_BANNER_AND_PORTAL_ID = {
  portalId: 12345,
  virtual_agent_portal_enabled_enabled: true, 
  portalTestingConfig: {
    testing_mode: true,
    enabled: true,
    testing_group: {
      users: [
        { id: 1, name: 'User 1' },
        { id: 2, name: 'User 2' }
      ],
      start_date: '2023-11-15T00:00:00Z'
    }
  }
};

// Mock services for API testing
class MockSuccessFetchService extends Service {
  request(url, options) {
    this.lastUrl = url;
    this.lastOptions = options;
    return resolve({ success: true });
  }
}

class MockFailureFetchService extends Service {
  request(url, options) {
    this.lastUrl = url;
    this.lastOptions = options;
    const error = new Error('Network Error');
    return reject(error);
  }
}

module('Integration | Component | admin/freddy-configs/additional-configs/ai-agent-rollout-banner', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    // Set up sinon and flash message stubs
    this.sinon = getSinonContext();
    this.flashMessages = this.owner.lookup('service:flash-messages');
    this.successStub = this.sinon.stub(this.flashMessages, 'success');
    this.dangerStub = this.sinon.stub(this.flashMessages, 'danger');
  });

  test('it renders banner when testing mode and enabled are true', async function(assert) {
    stubCurrentAccount(STUB_ACCOUNT_WITH_BANNER);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    assert.ok(AiAgentRolloutBannerPage.banner.isVisible, 'Banner is visible when conditions are met');
    assert.ok(AiAgentRolloutBannerPage.banner.text.isVisible, 'Banner text is displayed');
    assert.ok(AiAgentRolloutBannerPage.banner.launchButton.isVisible, 'Launch button is displayed');
  });

  test('it does not render banner when testing mode is false', async function(assert) {
    stubCurrentAccount(STUB_ACCOUNT_WITHOUT_BANNER);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    assert.notOk(AiAgentRolloutBannerPage.banner.isVisible, 'Banner is not visible when testing mode is false');
  });

  test('it does not render banner when enabled is false', async function(assert) {
    const accountWithEnabledFalse = {
      virtual_agent_portal_enabled: true,
      portalId: 12345,
      portalTestingConfig: {
        testing_mode: true,
        enabled: false,
        testing_group: {
          users: [{ id: 1, name: 'User 1' }],
          start_date: '2023-11-15T00:00:00Z'
        }
      }
    };
    
    stubCurrentAccount(accountWithEnabledFalse);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    assert.notOk(AiAgentRolloutBannerPage.banner.isVisible, 'Banner is not visible when enabled is false');
  });

  test('it does not render banner when hasFreddyConfig returns false', async function(assert) {
    const accountWithoutPortalConfig = {
      virtual_agent_portal_enabled: false,
      portalId: 12345,
      portalTestingConfig: {
        testing_mode: true,
        enabled: true,
        testing_group: {
          users: [{ id: 1, name: 'User 1' }],
          start_date: '2023-11-15T00:00:00Z'
        }
      }
    };
    
    stubCurrentAccount(accountWithoutPortalConfig);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    assert.notOk(AiAgentRolloutBannerPage.banner.isVisible, 'Banner is not visible when hasFreddyConfig returns false');
  });

  test('it can interact with launch button and modal', async function(assert) {
    stubCurrentAccount(STUB_ACCOUNT_WITH_BANNER);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    // Initially modal should not be visible
    assert.notOk(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is not visible initially');
    
    // Click launch button using page object
    await AiAgentRolloutBannerPage.banner.launchButton.click();
    
    // Modal should now be visible
    assert.ok(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is visible after clicking launch button');
  });

  test('it shows success message and closes modal on successful API call', async function(assert) {
    // Register mock fetch service that succeeds
    this.owner.register('service:fetch', MockSuccessFetchService);
    
    stubCurrentAccount(STUB_ACCOUNT_WITH_BANNER_AND_PORTAL_ID);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    // Open modal and confirm launch
    await AiAgentRolloutBannerPage.banner.launchButton.click();
    assert.ok(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is open before API call');
    
    // Use direct click for reliability
    await click('.ai-agent-rollout-banner-modal .btn-primary, .ai-agent-rollout-banner-modal [data-test-id="modal-submit"]');
    
    // Wait for async operations
    await new Promise(resolve => setTimeout(resolve, 0));
    
    // Check that success message was called
    assert.ok(this.successStub.calledOnce, 'Success flash message is shown');
    
    // Check that modal is closed
    assert.notOk(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is closed after successful API call');
  });

  test('it shows error message and closes modal on failed API call', async function(assert) {
    // Register mock fetch service that fails
    this.owner.register('service:fetch', MockFailureFetchService);
    
    stubCurrentAccount(STUB_ACCOUNT_WITH_BANNER_AND_PORTAL_ID);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    // Open modal and confirm launch
    await AiAgentRolloutBannerPage.banner.launchButton.click();
    assert.ok(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is open before API call');
    
    // Use direct click for reliability
    await click('.ai-agent-rollout-banner-modal .btn-primary, .ai-agent-rollout-banner-modal [data-test-id="modal-submit"]');
    
    // Wait for async operations
    await new Promise(resolve => setTimeout(resolve, 0));
    
    // Check that error message was called
    assert.ok(this.dangerStub.calledOnce, 'Error flash message is shown');
    
    // Check that modal is closed
    assert.notOk(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is closed after failed API call');
  });

  test('it can cancel modal without making API call', async function(assert) {
    // Register mock fetch service to track if calls are made
    this.owner.register('service:fetch', MockSuccessFetchService);
    const fetchService = this.owner.lookup('service:fetch');
    
    stubCurrentAccount(STUB_ACCOUNT_WITH_BANNER_AND_PORTAL_ID);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    // Open modal
    await AiAgentRolloutBannerPage.banner.launchButton.click();
    assert.ok(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is open');
    
    // Cancel modal using direct click (more reliable than page object)
    await click('.ai-agent-rollout-banner-modal .btn-default, .ai-agent-rollout-banner-modal [data-test-id="modal-cancel"], .ai-agent-rollout-banner-modal .modal-footer button:last-child');
    
    // Check that modal is closed and no API call was made
    assert.notOk(AiAgentRolloutBannerPage.modal.isVisible, 'Modal is closed after cancel');
    assert.notOk(fetchService.lastUrl, 'No API call was made when canceling');
  });

  test('it calls correct API endpoint when launching', async function(assert) {
    // Register mock fetch service to track API calls
    this.owner.register('service:fetch', MockSuccessFetchService);
    const fetchService = this.owner.lookup('service:fetch');
    
    stubCurrentAccount(STUB_ACCOUNT_WITH_BANNER_AND_PORTAL_ID);
    
    await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::AiAgentRolloutBanner />`);
    
    // Open modal and confirm launch
    await AiAgentRolloutBannerPage.banner.launchButton.click();
    await click('.ai-agent-rollout-banner-modal .btn-primary, .ai-agent-rollout-banner-modal [data-test-id="modal-submit"]');
    
    // Wait for async operations
    await new Promise(resolve => setTimeout(resolve, 0));
    
    // Verify the correct endpoint was called
    const expectedUrl = `/itil/portals/12345/va/launch`;
    assert.equal(fetchService.lastUrl, expectedUrl, 'Correct API endpoint is called');
    assert.equal(fetchService.lastOptions.method, 'POST', 'API call uses POST method');
  });
});
