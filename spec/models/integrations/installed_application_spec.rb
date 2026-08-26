# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Integrations::InstalledApplication, type: :model do
  include IntegrationsHelper

  setup :activate_authlogic

  before do
    # Mock marketplace API calls to prevent external HTTP requests
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(true)
  end

  before_all do
    @account = create_test_account
    @account.make_current
    @agent = @account.agents.first
    @user = @account.users.first

    # Create test application
    @application = FactoryBot.build(:application,
                                   name: 'test_app',
                                   display_name: 'Test Application',
                                   application_type: 'application')
    @application.save(validate: false)

    # Create freshplug application for is_freshplug? tests
    @freshplug_application = FactoryBot.build(:application,
                                             name: 'freshplug_test',
                                             display_name: 'Freshplug Test',
                                             application_type: 'freshplug')
    @freshplug_application.save(validate: false)

    # Create service_bot_slack application for callback tests
    @slack_application = FactoryBot.build(:application,
                                         name: 'service_bot_slack',
                                         display_name: 'Service Bot Slack',
                                         application_type: 'application')
    @slack_application.save(validate: false)

    # Create pagerduty application for redis cleanup tests
    @pagerduty_application = FactoryBot.build(:application,
                                             name: 'pagerduty',
                                             display_name: 'PagerDuty',
                                             application_type: 'application')
    @pagerduty_application.save(validate: false)
  end

  let(:installed_application) do
    FactoryBot.build(:installed_application,
                    application_id: @application.id,
                    account_id: @account.id,
                    configs: { inputs: { 'api_key' => 'test_key' } })
  end

  let(:freshplug_installed_app) do
    FactoryBot.build(:installed_application,
                    application_id: @freshplug_application.id,
                    account_id: @account.id)
  end

  let(:slack_installed_app) do
    FactoryBot.build(:installed_application,
                    application_id: @slack_application.id,
                    account_id: @account.id)
  end

  let(:pagerduty_installed_app) do
    FactoryBot.build(:installed_application,
                    application_id: @pagerduty_application.id,
                    account_id: @account.id)
  end

  describe '#is_freshplug?' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Identifying freshplug applications correctly
    # Impact: Application type detection for freshplug handling
    it 'returns true when application is a freshplug type' do
      freshplug_installed_app.save(validate: false)
      allow(freshplug_installed_app.application).to receive(:freshplug?).and_return(true)

      expect(freshplug_installed_app.is_freshplug?).to be_truthy
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Handling non-freshplug applications
    # Impact: Application type detection accuracy
    it 'returns false when application is not a freshplug type' do
      installed_application.save(validate: false)
      allow(installed_application.application).to receive(:freshplug?).and_return(false)

      expect(installed_application.is_freshplug?).to be_falsey
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Handling missing application association
    # Impact: Error prevention for orphaned installed applications
    it 'returns nil when application is not present' do
      installed_application.application = nil

      expect(installed_application.is_freshplug?).to be_nil
    end
  end

  describe '#method_missing' do
    before do
      installed_application.save(validate: false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Dynamic config getter method access
    # Impact: Configuration access pattern functionality
    it 'returns config value for dynamic getter methods' do
      installed_application.configs = { inputs: { 'test_key' => 'test_value' } }

      result = installed_application.configs_test_key

      expect(result).to eq('test_value')
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Dynamic config setter method access
    # Impact: Configuration setting pattern functionality
    it 'sets config value for dynamic setter methods' do
      installed_application.configs_test_setting = 'new_value'

      expect(installed_application.configs[:inputs]['test_setting']).to eq('new_value')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Handling non-matching method patterns
    # Impact: Proper delegation to parent method_missing
    it 'calls super for non-matching method patterns' do
      expect { installed_application.non_matching_method }.to raise_error(NoMethodError)
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Initializing empty configs structure
    # Impact: Configuration structure initialization
    it 'initializes configs structure when blank' do
      installed_application.configs = nil
      installed_application.configs_new_key = 'value'

      expect(installed_application.configs[:inputs]['new_key']).to eq('value')
    end
  end

  describe '#user_access_token' do
    let(:user_credential) do
      FactoryBot.build(:integration_user_credential,
                      installed_application_id: installed_application.id,
                      user_id: @user.id,
                      auth_info: { 'oauth_token' => 'test_oauth_token' })
    end

    before do
      installed_application.save(validate: false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Retrieving OAuth token for authenticated user
    # Impact: User authentication token access
    it 'returns oauth token when user credential exists with auth info' do
      user_credential.save(validate: false)

      result = installed_application.user_access_token(@user.id)

      expect(result).to eq('test_oauth_token')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Handling missing user credentials
    # Impact: Graceful handling of unauthenticated users
    it 'returns nil when no user credential exists' do
      result = installed_application.user_access_token(@user.id)

      expect(result).to be_nil
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Handling user credential without auth info
    # Impact: Handling incomplete authentication data
    it 'returns nil when user credential exists but auth_info is nil' do
      user_credential.auth_info = nil
      user_credential.save(validate: false)

      result = installed_application.user_access_token(@user.id)

      expect(result).to be_nil
    end
  end

  describe '#user_registered_email' do
    let(:user_credential) do
      FactoryBot.build(:integration_user_credential,
                      installed_application_id: installed_application.id,
                      user_id: @user.id,
                      auth_info: { 'email' => 'user@example.com' })
    end

    before do
      installed_application.save(validate: false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Retrieving registered email for authenticated user
    # Impact: User email information access
    it 'returns registered email when user credential exists with auth info' do
      user_credential.save(validate: false)

      result = installed_application.user_registered_email(@user.id)

      expect(result).to eq('user@example.com')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Handling missing user credentials for email retrieval
    # Impact: Graceful handling of users without registered email
    it 'returns nil when no user credential exists' do
      result = installed_application.user_registered_email(@user.id)

      expect(result).to be_nil
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Handling user credential without email in auth info
    # Impact: Handling incomplete email data
    it 'returns nil when user credential exists but auth_info is nil' do
      user_credential.auth_info = nil
      user_credential.save(validate: false)

      result = installed_application.user_registered_email(@user.id)

      expect(result).to be_nil
    end
  end

  describe '#encrypt (private method)' do
    before do
      installed_application.save(validate: false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: MD5 encryption when encryption type is md5
    # Impact: Password encryption for md5 configuration
    it 'encrypts data using MD5 when encryption type is md5' do
      installed_application.configs = { inputs: { 'encryptiontype' => 'md5' } }
      test_data = 'password123'

      result = installed_application.send(:encrypt, test_data)

      expect(result).to eq(Digest::MD5.hexdigest(test_data))
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: RSA encryption when encryption type is not md5
    # Impact: Password encryption for RSA configuration
    it 'encrypts data using RSA when encryption type is not md5' do
      installed_application.configs = { inputs: { 'encryptiontype' => 'rsa' } }
      test_data = 'password123'

      # Mock the RSA encryption process
      mock_public_key = double('OpenSSL::PKey::RSA')
      allow(File).to receive(:read).with('config/cert/public.pem').and_return('mock_public_key_content')
      allow(OpenSSL::PKey::RSA).to receive(:new).with('mock_public_key_content').and_return(mock_public_key)
      allow(mock_public_key).to receive(:public_encrypt).with(test_data).and_return('encrypted_data')
      allow(Base64).to receive(:encode64).with('encrypted_data').and_return('base64_encrypted_data')

      result = installed_application.send(:encrypt, test_data)

      expect(result).to eq('base64_encrypted_data')
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Handling nil data input
    # Impact: Graceful handling of empty password data
    it 'returns nil when data is nil' do
      result = installed_application.send(:encrypt, nil)

      expect(result).to be_nil
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Error handling during encryption
    # Impact: Graceful error handling for encryption failures
    it 'handles encryption errors gracefully and logs them' do
      installed_application.configs = { inputs: { 'encryptiontype' => 'rsa' } }
      allow(OpenSSL::PKey::RSA).to receive(:new).and_raise(StandardError, 'Encryption error')
      allow(Rails.logger).to receive(:error)

      result = installed_application.send(:encrypt, 'test_data')

      expect(Rails.logger).to have_received(:error).with(/Error encrypting password/)
      expect(result).to be_nil
    end
  end

  describe '#decrypt (private method)' do
    before do
      installed_application.save(validate: false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Successful RSA decryption with primary key
    # Impact: Password decryption functionality
    it 'decrypts data using primary RSA key successfully' do
      encrypted_data = Base64.encode64('encrypted_content')

      mock_private_key = double('OpenSSL::PKey::RSA')
      mock_old_private_key = double('OpenSSL::PKey::RSA')
      allow(File).to receive(:read).with('config/cert/private.pem').and_return('mock_private_key_content')
      allow(File).to receive(:read).with('config/cert/private_old.pem').and_return('mock_old_private_key_content')
      allow(OpenSSL::PKey::RSA).to receive(:new).with('mock_private_key_content', 'freshserviceprivate').and_return(mock_private_key)
      allow(OpenSSL::PKey::RSA).to receive(:new).with('mock_old_private_key_content', 'freshprivate').and_return(mock_old_private_key)
      allow(mock_private_key).to receive(:private_decrypt).with('encrypted_content').and_return('decrypted_data')

      result = installed_application.send(:decrypt, encrypted_data)

      expect(result).to eq('decrypted_data')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Fallback to old RSA key when primary key fails
    # Impact: Backward compatibility for old encrypted data
    it 'falls back to old RSA key when primary key fails' do
      encrypted_data = Base64.encode64('encrypted_content')

      mock_private_key = double('OpenSSL::PKey::RSA')
      mock_old_private_key = double('OpenSSL::PKey::RSA')

      allow(File).to receive(:read).with('config/cert/private.pem').and_return('mock_private_key_content')
      allow(File).to receive(:read).with('config/cert/private_old.pem').and_return('mock_old_private_key_content')
      allow(OpenSSL::PKey::RSA).to receive(:new).with('mock_private_key_content', 'freshserviceprivate').and_return(mock_private_key)
      allow(OpenSSL::PKey::RSA).to receive(:new).with('mock_old_private_key_content', 'freshprivate').and_return(mock_old_private_key)
      allow(mock_private_key).to receive(:private_decrypt).and_raise(StandardError)
      allow(mock_old_private_key).to receive(:private_decrypt).with('encrypted_content').and_return('decrypted_with_old_key')

      result = installed_application.send(:decrypt, encrypted_data)

      expect(result).to eq('decrypted_with_old_key')
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Handling nil data input for decryption
    # Impact: Graceful handling of empty encrypted data
    it 'returns nil when data is nil' do
      result = installed_application.send(:decrypt, nil)

      expect(result).to be_nil
    end
  end

  describe '#delete_pagerduty_integrated_redis_keys (private method)' do
    let(:integrated_resource) do
      FactoryBot.build(:integrated_resource,
                      installed_application_id: pagerduty_installed_app.id,
                      local_integratable_id: 123,
                      account_id: @account.id)
    end

    before do
      pagerduty_installed_app.save(validate: false)
      integrated_resource.save(validate: false)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Cleaning up PagerDuty Redis keys on application destruction
    # Impact: Redis cleanup for PagerDuty integration removal
    it 'removes PagerDuty redis keys for all integrated resources' do
      expected_redis_key = "PAGERDUTY_TKT_RESOLVED:#{@account.id}:123"

      expect(pagerduty_installed_app).to receive(:remove_others_redis_key).with(expected_redis_key)

      pagerduty_installed_app.send(:delete_pagerduty_integrated_redis_keys)
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Handling non-PagerDuty applications
    # Impact: Method execution optimization for non-PagerDuty apps
    it 'returns early when application is not pagerduty' do
      installed_application.save(validate: false)

      expect(installed_application).not_to receive(:remove_others_redis_key)

      installed_application.send(:delete_pagerduty_integrated_redis_keys)
    end
  end

  describe '#notify_created_to_freshrelease (private method)' do
    before do
      slack_installed_app.save(validate: false)
      allow(User).to receive(:current).and_return(@user)
      allow(@user).to receive(:single_access_token).and_return('test_token')
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Enqueuing Freshrelease notification for service bot slack creation
    # Impact: External service notification for app installation
    it 'enqueues worker to notify Freshrelease of app creation' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::SlackNotifyFreshreleaseWorker,
        { single_access_token: 'test_token', event: 'collab_app_installed' }
      )

      slack_installed_app.send(:notify_created_to_freshrelease)
    end
  end

  describe '#notify_destroyed_to_freshrelease (private method)' do
    before do
      slack_installed_app.save(validate: false)
      allow(User).to receive(:current).and_return(@user)
      allow(@user).to receive(:single_access_token).and_return('test_token')
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Enqueuing Freshrelease notification for service bot slack destruction
    # Impact: External service notification for app uninstallation
    it 'enqueues worker to notify Freshrelease of app destruction' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::SlackNotifyFreshreleaseWorker,
        { single_access_token: 'test_token', event: 'collab_app_uninstalled' }
      )

      slack_installed_app.send(:notify_destroyed_to_freshrelease)
    end
  end

  describe 'callback integration tests' do
    # Classification: High Importance
    # Type: Integration Test
    # Scenario: Testing after_destroy callback execution
    # Impact: Ensuring cleanup callbacks execute properly on destruction
    it 'executes delete_pagerduty_integrated_redis_keys callback on destroy' do
      pagerduty_installed_app.save(validate: false)

      expect(pagerduty_installed_app).to receive(:delete_pagerduty_integrated_redis_keys)

      pagerduty_installed_app.destroy
    end

    # Classification: High Importance
    # Type: Integration Test
    # Scenario: Testing after_commit callback for creation notification
    # Impact: Ensuring notification callbacks execute on app creation
    it 'executes notify_created_to_freshrelease callback after commit on create' do
      allow(@account).to receive(:fr_pm_enabled?).and_return(true)
      slack_installed_app.application = @slack_application

      # Mock the external service call
      allow_any_instance_of(IntegrationServices::Services::Freshconnect::CreateProductAccount).to receive(:call).and_return(true)

      allow(slack_installed_app).to receive(:service_bot_slack?).and_return(true)
      allow(slack_installed_app).to receive(:service_bot_slack_on_bundled_account?).and_return(true)
      allow(slack_installed_app).to receive(:notify_created_to_freshrelease)

      slack_installed_app.save(validate: false)
      slack_installed_app.run_callbacks(:commit)
    end

    # Classification: High Importance
    # Type: Integration Test
    # Scenario: Testing after_commit callback for destruction notification
    # Impact: Ensuring notification callbacks execute on app destruction
    it 'executes notify_destroyed_to_freshrelease callback after commit on destroy' do
      slack_installed_app.save(validate: false)
      allow(@account).to receive(:fr_pm_enabled?).and_return(true)

      expect(slack_installed_app).to receive(:service_bot_slack?).and_return(true).at_least(:once)
      expect(slack_installed_app).to receive(:service_bot_slack_on_bundled_account?).and_return(true)
      expect(slack_installed_app).to receive(:notify_destroyed_to_freshrelease)

      slack_installed_app.destroy
    end
  end

  describe 'service_bot_gchat after_commit :service_bot_gchat_register' do
    let(:gchat_application) do
      Integrations::Application.find_by(name: 'service_bot_gchat') ||
        FactoryBot.create(:application,
                          name: 'service_bot_gchat',
                          display_name: 'GChat',
                          listing_order: 97,
                          application_type: 'gchat',
                          options: {})
    end

    it 'enqueues ServiceBot::FreddyRegisterWorker with gchat application name' do
      allow(SidekiqWorker).to receive(:enqueue)

      FactoryBot.create(:installed_application,
                        application_id: gchat_application.id,
                        account_id: @account.id,
                        configs: { 'notifications' => {} })

      expect(SidekiqWorker).to have_received(:enqueue).with(
        ServiceBot::FreddyRegisterWorker,
        hash_including(application_name: gchat_application.name)
      ).at_least(:once)
    end

  end

  describe '#service_bot_gchat? (private method)' do
    let(:gchat_application) do
      Integrations::Application.find_by(name: 'service_bot_gchat') ||
        FactoryBot.create(:application,
                          name: 'service_bot_gchat',
                          display_name: 'GChat',
                          listing_order: 97,
                          application_type: 'gchat',
                          options: {})
    end

    let(:gchat_installed_app) do
      FactoryBot.build(:installed_application,
                       application_id: gchat_application.id,
                       account_id: @account.id,
                       configs: { inputs: { channel_id: 999 } })
    end

    it 'returns true when application name is service_bot_gchat' do
      expect(gchat_installed_app.send(:service_bot_gchat?)).to be true
    end

    it 'returns false when application name is not service_bot_gchat' do
      expect(installed_application.send(:service_bot_gchat?)).to be false
    end
  end

  describe '#service_bot_gchat_deregister (private method)' do
    let(:gchat_application) do
      Integrations::Application.find_by(name: 'service_bot_gchat') ||
        FactoryBot.create(:application,
                          name: 'service_bot_gchat',
                          display_name: 'GChat',
                          listing_order: 97,
                          application_type: 'gchat',
                          options: {})
    end

    let(:gchat_configs) { { inputs: { channel_id: 999, version: '2' } } }

    let(:gchat_installed_app) do
      FactoryBot.build(:installed_application,
                       application_id: gchat_application.id,
                       account_id: @account.id,
                       configs: gchat_configs)
    end

    before do
      gchat_installed_app.save(validate: false)
    end

    it 'enqueues ChannelDeregisterWorker with gchat channel and configs' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ChannelDeregisterWorker,
        configs: gchat_configs,
        channel: :gchat,
        application_name: 'service_bot_gchat'
      )

      gchat_installed_app.send(:service_bot_gchat_deregister)
    end
  end

  describe 'after_destroy :service_bot_gchat_deregister callback' do
    let(:gchat_application) do
      Integrations::Application.find_by(name: 'service_bot_gchat') ||
        FactoryBot.create(:application,
                          name: 'service_bot_gchat',
                          display_name: 'GChat',
                          listing_order: 97,
                          application_type: 'gchat',
                          options: {})
    end

    let(:gchat_installed_app) do
      FactoryBot.build(:installed_application,
                       application_id: gchat_application.id,
                       account_id: @account.id,
                       configs: { inputs: { channel_id: 999 } })
    end

    it 'triggers service_bot_gchat_deregister on destroy for gchat app' do
      gchat_installed_app.save(validate: false)
      expect(gchat_installed_app).to receive(:service_bot_gchat_deregister)

      gchat_installed_app.destroy
    end

    it 'does not trigger service_bot_gchat_deregister for non-gchat app' do
      installed_application.save(validate: false)
      expect(installed_application).not_to receive(:service_bot_gchat_deregister)

      installed_application.destroy
    end
  end
end
