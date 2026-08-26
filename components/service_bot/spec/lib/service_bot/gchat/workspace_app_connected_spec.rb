# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::WorkspaceAppConnected, type: :unit do
  include IntegrationsHelper

  def gchat_workspace_params(account:, user_email:, channel_id: 78_398_662_313_266_007_94, space_id: 'spaces/AAAAtest')
    {
      params: {
        'client' => {
          'account_id' => account.id,
          'channel_id' => channel_id,
          'channel_unique_id' => space_id,
          'app_version' => '2'
        },
        'app_users' => [{ 'email' => user_email }]
      }.with_indifferent_access
    }
  end

  before do
    @account.instance_variable_set(:@installed_apps, nil)
    @account.remove_instance_variable(:@cached_installed_apps) if @account.instance_variable_defined?(:@cached_installed_apps)
    @account.make_current
    @agent.make_current
    allow(SidekiqWorker).to receive(:enqueue)
    @gchat_application = Integrations::Application.find_by(name: 'service_bot_gchat') ||
                         create_application(
                           name: 'service_bot_gchat',
                           display_name: 'GChat',
                           listing_order: 99,
                           options: {},
                           application_type: 'gchat'
                         )
    @account.installed_applications.where(application_id: @gchat_application.id).delete_all
  end

  describe '#call' do
    context 'when no gchat installed application exists' do
      before do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
      end

      it 'creates installed application with channel_id, space_id and version' do
        service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
        service.call

        app = service.send(:gchat_app)
        expect(app).to be_a(Integrations::InstalledApplication)
        expect(app.configs['channel_id']).to eq(78_398_662_313_266_007_94)
        expect(app.configs['space_id']).to eq('spaces/AAAAtest')
        expect(app.configs['version']).to eq('V2')
      end

      it 'merges default notification configs' do
        service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
        service.call

        app = service.send(:gchat_app)
        expect(app.configs['notifications']).to include(
          'ticket_reply' => true,
          'ticket_status_change' => true
        )
      end
    end

    context 'when existing installed application has nil configs' do
      let(:existing) do
        app = Integrations::InstalledApplication.new(application: @gchat_application, account_id: @account.id, configs: {})
        app.define_singleton_method(:configs) { @_cfgs }
        app.define_singleton_method(:configs=) { |v| @_cfgs = v }
        app.instance_variable_set(:@_cfgs, nil)
        app
      end

      before do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(existing)
        allow(existing).to receive(:save!).and_return(true)
      end

      it 'assigns default_configs via ||= and persists them' do
        described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email)).call

        expect(existing.configs).to be_present
        expect(existing.configs['notifications']).to eq(
          'ticket_reply' => true,
          'ticket_status_change' => true,
          'sr_approval' => true,
          'change_approval' => true
        )
        expect(existing.configs['channel_id']).to eq(78_398_662_313_266_007_94)
        expect(existing.configs['space_id']).to eq('spaces/AAAAtest')
        expect(existing.configs['version']).to eq('V2')
      end
    end

    context 'when gchat installed application already exists' do
      let(:existing) do
        Integrations::InstalledApplication.new(
          application: @gchat_application,
          account_id: @account.id,
          configs: { 'notifications' => { 'ticket_reply' => true }, 'channel_id' => 111, 'space_id' => 'spaces/existing' }
        )
      end

      before do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(existing)
        allow(existing).to receive(:save!).and_return(true)
      end

      it 'fills missing channel_id and space_id without overwriting existing values' do
        described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email, channel_id: 999, space_id: 'spaces/new')).call

        expect(existing.configs['channel_id']).to eq(111)
        expect(existing.configs['space_id']).to eq('spaces/existing')
        expect(existing.configs['version']).to eq('V2')
      end
    end

    context 'when user email does not match a product user' do
      before do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
      end

      it 'uses system user for make_current and still saves configs' do
        service = nil
        expect do
          service = described_class.new(gchat_workspace_params(account: @account, user_email: 'unknown@example.com'))
          service.call
        end.not_to raise_error

        expect(service.send(:gchat_app)).to be_a(Integrations::InstalledApplication)
      end
    end

    context 'when user lookup raises' do
      before do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
      end

      it 'logs the error, falls back to system user, and still saves the installed app' do
        users_mock = double('users')
        allow(users_mock).to receive(:find_by).with(email: @agent.email).and_raise(StandardError.new('database unavailable'))
        allow_any_instance_of(Account).to receive(:users).and_return(users_mock)
        allow(Rails.logger).to receive(:error)
        allow(Rails.logger).to receive(:info)

        service = nil
        expect do
          service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
          service.call
        end.not_to raise_error

        expect(Rails.logger).to have_received(:error).with(/GChat WorkspaceAppConnected: Error finding user: database unavailable/).at_least(:once)
        expect(service.send(:gchat_app)).to be_a(Integrations::InstalledApplication)
      end
    end

    context 'when configs save succeeds' do
      before do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
      end

      it 'logs install summary' do
        allow(Rails.logger).to receive(:info)

        described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email)).call

        expect(Rails.logger).to have_received(:info).with(
          %r{GChat WorkspaceAppConnected: InstalledApplication saved for account #{@account.id}, channel_id=7839866231326600794, space_id=spaces/AAAAtest}
        )
      end
    end
  end

  describe '#initialize' do
    it 'sets Account.current as @account' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.instance_variable_get(:@account)).to eq(@account)
    end

    it 'makes the matched user current when email is valid' do
      described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(User.current).to eq(@agent)
    end

    it 'falls back to system_user when app_users is nil' do
      params = gchat_workspace_params(account: @account, user_email: @agent.email)
      params[:params].delete(:app_users)

      described_class.new(params)
      expect(User.current).to eq(@account.system_user_from_cache)
    end

    it 'falls back to system_user when app_users is empty' do
      params = gchat_workspace_params(account: @account, user_email: @agent.email)
      params[:params][:app_users] = []

      described_class.new(params)
      expect(User.current).to eq(@account.system_user_from_cache)
    end
  end

  describe '#email (private)' do
    it 'extracts email from the first app_user' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:email)).to eq(@agent.email)
    end

    it 'returns nil when app_users key is absent' do
      params = gchat_workspace_params(account: @account, user_email: @agent.email)
      params[:params].delete(:app_users)
      service = described_class.new(params)
      expect(service.send(:email)).to be_nil
    end

    it 'returns nil when app_users is empty' do
      params = gchat_workspace_params(account: @account, user_email: @agent.email)
      params[:params][:app_users] = []
      service = described_class.new(params)
      expect(service.send(:email)).to be_nil
    end
  end

  describe '#installed_app (private)' do
    it 'is memoized' do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      result1 = service.send(:installed_app)
      result2 = service.send(:installed_app)
      expect(result1).to equal(result2)
    end
  end

  describe '#application (private)' do
    it 'finds the service_bot_gchat application' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:application)).to eq(@gchat_application)
    end

    it 'is memoized' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      result1 = service.send(:application)
      result2 = service.send(:application)
      expect(result1).to equal(result2)
    end
  end

  describe '#numeric_channel_id (private)' do
    it 'returns the channel_id from params' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:numeric_channel_id)).to eq(78_398_662_313_266_007_94)
    end

    it 'is memoized' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      result1 = service.send(:numeric_channel_id)
      result2 = service.send(:numeric_channel_id)
      expect(result1).to equal(result2)
    end
  end

  describe '#space_unique_id (private)' do
    it 'returns the channel_unique_id from params' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:space_unique_id)).to eq('spaces/AAAAtest')
    end

    it 'is memoized' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      result1 = service.send(:space_unique_id)
      result2 = service.send(:space_unique_id)
      expect(result1).to equal(result2)
    end
  end

  describe '#default_configs (private)' do
    it 'returns expected notification keys' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      configs = service.send(:default_configs)
      expect(configs['notifications']).to eq(
        'ticket_reply' => true,
        'ticket_status_change' => true,
        'sr_approval' => true,
        'change_approval' => true
      )
    end
  end

  describe '#user_from_email (private)' do
    it 'returns the user matching the email' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:user_from_email)).to eq(@agent)
    end

    it 'returns nil when email is blank' do
      params = gchat_workspace_params(account: @account, user_email: @agent.email)
      params[:params][:app_users] = [{ 'email' => '' }]
      service = described_class.new(params)
      expect(service.send(:user_from_email)).to be_nil
    end
  end

  describe '#system_user (private)' do
    it 'returns the account system user' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:system_user)).to eq(@account.system_user_from_cache)
    end
  end

  describe 'welcome notification enqueue' do
    before do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
    end

    it 'enqueues ServiceBotNotificationsWorker with welcome_message when app user matches a product user' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ::ServiceBot::ServiceBotNotificationsWorker,
        hash_including(
          config_name: :welcome_message,
          options: hash_including(notifier_id: @agent.id, workspace_id: 'spaces/AAAAtest'),
          channel_type: :service_bot_gchat
        )
      )

      described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email)).call
    end

    it 'does not enqueue when app user email does not match any product user' do
      described_class.new(gchat_workspace_params(account: @account, user_email: 'unknown-welcome@example.com')).call

      expect(SidekiqWorker).not_to have_received(:enqueue)
    end
  end

  describe '#gchat_app (private)' do
    it 'returns the existing installed app when present' do
      existing = @account.installed_applications.create!(
        application: @gchat_application,
        configs: { 'channel_id' => 1 }
      )
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(existing)
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      expect(service.send(:gchat_app)).to eq(existing)
    end

    it 'builds a new installed app when none exists' do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)

      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      app = service.send(:gchat_app)

      expect(app).to be_a(Integrations::InstalledApplication)
      expect(app).to be_new_record
    end
  end

  describe '#new_gchat_app (private)' do
    it 'is memoized' do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)

      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))
      first = service.send(:new_gchat_app)
      second = service.send(:new_gchat_app)
      expect(first).to equal(second)
    end
  end

  describe '#send_welcome_to_admin (private)' do
    it 'returns early without enqueuing when admin cannot be resolved' do
      params = gchat_workspace_params(account: @account, user_email: 'missing-admin@example.com')
      service = described_class.new(params)

      expect(SidekiqWorker).not_to receive(:enqueue)
      service.send(:send_welcome_to_admin)
    end

    it 'enqueues welcome notification when admin is present' do
      service = described_class.new(gchat_workspace_params(account: @account, user_email: @agent.email))

      expect(SidekiqWorker).to receive(:enqueue).with(
        ::ServiceBot::ServiceBotNotificationsWorker,
        hash_including(
          config_name: :welcome_message,
          options: hash_including(notifier_id: @agent.id, workspace_id: 'spaces/AAAAtest'),
          channel_type: :service_bot_gchat
        )
      )

      service.send(:send_welcome_to_admin)
    end
  end
end
