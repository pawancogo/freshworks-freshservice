# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::Freshchannel::InstallTokenGenerator do
  setup :activate_authlogic

  def proxy_obj
    Faraday::Response.new(status: 200, body: { 'state': 'some random token' }.with_indifferent_access)
  end

  before { @agent.make_current }
  describe '#slack' do
    before_all do
      @agent.make_current
    end

    it 'should render some random token' do
      org = Organisation.new(id: 80, org_uid: 'org_1', name: 'sample-dnd', msp_org: false, created_at: Time.zone.parse('2024-01-19 10:02:08'), updated_at: Time.zone.parse('2024-01-19 10:02:08'), domain: 'sample-dnd.myfreshworks.dev', alternate_domain: nil)
      allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(org)
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow(Rails.env).to receive(:production?).and_return(true)
      response = described_class.new(params: input_params(:slack)).call
      expect(response).to be_equal('some random token')
    end

    it 'should have nil query_params when workspace_id is not provided and channel_id is blank' do
      allow(Account.current).to receive(:slack_app).and_return(true)
      workspace = instance_double('ServiceBot::Slack::CurrentWorkspace', channel_id: nil)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_return(workspace)
      generator = described_class.new(params: input_params(:slack))
      expect(generator.send(:query_params)).to be_nil
    end

    it 'should include workspace_id in query_params when channel_id is present' do
      allow(Account.current).to receive(:slack_app).and_return(true)
      workspace_id = 'T0AQH5LUZSL'
      channel_id = '7839066231326635813'
      workspace = instance_double('ServiceBot::Slack::CurrentWorkspace', channel_id: channel_id)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: workspace_id).and_return(workspace)
      generator = described_class.new(params: input_params(:slack).merge({ workspace_id: workspace_id }))
      expect(generator.send(:query_params)).to eq({ channel_id: channel_id, workspace_id: workspace_id })
    end

    context '#version' do
      it 'should be fetched from the util method if user is an admin' do
        payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token", is_admin_user: true })).send('payload')
        expect(payload['version']).to eq('3')
      end

      it 'should be fetched from the util method if is_user_admin is nil' do
        payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" })).send('payload')
        expect(payload['version']).to eq('3')
      end

      it 'should be fetched from the util method if there is no existing installation' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
        payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token", is_admin_user: false })).send('payload')
        expect(payload['version']).to eq('3')
      end

      it 'should be fetched from the db if the app is already installed' do
        allow(Account.current).to receive(:slack_app).and_return(slack_installed_application)
        payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token", is_admin_user: false })).send('payload')
        expect(payload['version']).to eq('3')
      end

      context 'when mee_slack_reactions_write_version flag is enabled' do
        it 'sets install version to 4' do
          allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
          payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" })).send('payload')
          expect(payload['version']).to eq('4')
        end
      end

      context 'when mee_slack_reactions_write_version flag is not enabled' do
        it 'sets install version to 3' do
          allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
          payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" })).send('payload')
          expect(payload['version']).to eq('3')
        end
      end
    end

    context 'is beta flag' do
      it 'should be true when install version is greater than stable version' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:version).and_return('4')
        payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" })).send('payload')
        expect(payload['is_beta']).to be_truthy
      end

      it 'should be false when version is fetched from existing installation' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(slack_installed_application)
        payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token", is_admin_user: false })).send('payload')
        expect(payload['is_beta']).to be_falsey
      end
    end
  end

  describe '#zoom' do
    it 'should render some random token' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      response = described_class.new(params: input_params(:zoom)).call
      expect(response).to be_equal('some random token')
    end

    context 'is beta flag' do
      it 'should not be sent ' do
        @agent.make_current
        payload = described_class.new(params: input_params(:zoom).merge({ installation_url: "#{SERVICE_BOT_CONFIG[:zoom][:host]}/api/v2/oauth/install_token?with=install_url}" })).send('payload')
        expect(payload.key?('is_beta')).to be_falsey
      end
    end
  end

  describe '#msteams' do
    before_all do
      @agent.make_current
    end

    context 'When app is not installed' do
      it 'should render some random token' do
        allow_any_instance_of(described_class).to receive(:installed_app).and_return(nil)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        response = described_class.new(params: input_params(:msteams)).call
        expect(response).to be_equal('some random token')
      end
    end

    context 'When app is installed' do
      it 'should render some random token' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_application)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        response = described_class.new(params: input_params('msteams')).call
        expect(response).to be_equal('some random token')
      end
    end

    context '#version' do
      it 'should be fetched from the util method if user is an admin' do
        payload = described_class.new(params: input_params('msteams').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token", is_admin_user: true })).send('payload')
        expect(payload['version']).to eq('6')
      end

      it 'should be fetched from the util method if is_user_admin is nil' do
        payload = described_class.new(params: input_params('msteams').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token" })).send('payload')
        expect(payload['version']).to eq('6')
      end

      it 'should be fetched from the util method if there is no existing installation' do
        payload = described_class.new(params: input_params('msteams').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token", is_admin_user: false })).send('payload')
        expect(payload['version']).to eq('6')
      end

      it 'should be fetched from the db if the app is already installed' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_application)
        payload = described_class.new(params: input_params('msteams').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token", is_admin_user: false })).send('payload')
        expect(payload['version']).to eq('3')
      end

    end

    context 'is beta flag' do
      context 'when redis entry is not present' do
        it 'should be false when version is fetched from existing installation' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_application)
          payload = described_class.new(params: input_params('msteams').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token", is_admin_user: false })).send('payload')
          expect(payload['is_beta']).to be_falsey
        end
      end
    end

    context 'enable_multi_arch flag', account_mode: :msp  do
      context 'when channel_type is msteams and multi_msteams_tenant is enabled' do
        before do
        end
        it 'sets enable_multi_arch to true in install token api' do
          payload = described_class.new(params: input_params('msteams').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token" })).send('payload')
          expect(payload['enable_multi_arch']).to eq(true)
        end
      end

      context 'when channel type is not msteams' do
        before do
        end
        it 'does not set enable_multi_arch for non-msteams channels' do
          allow(WorkspaceStrategies::Helpers::ServiceBot).to receive(:fetch).with(:multi_msteams_tenant?).and_return(true)
          payload = described_class.new(params: input_params('slack').merge({ installation_url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" })).send('payload')
          expect(payload['enable_multi_arch']).to be_nil
        end
      end
    end
  end

  describe 'CHANNEL_MAP[:gchat]' do
    let(:gchat_map) { described_class::CHANNEL_MAP[:gchat] }

    it 'has name GCHAT' do
      expect(gchat_map[:name]).to eq('GCHAT')
    end

    it 'has a dev_pod' do
      expected = SERVICE_BOT_CONFIG[:freshchannel][:share_pod_name].presence || AppConfig[:base_domain][Rails.env]
      expect(gchat_map[:dev_pod]).to eq(expected)
    end

    it 'has a version lambda that delegates to gchat_version' do
      expect(gchat_map[:version]).to respond_to(:call)
    end
  end

  describe 'CHANNEL_PROPERTIES[:gchat]' do
    let(:gchat_props) { described_class::CHANNEL_PROPERTIES[:gchat] }

    it 'has create_channel lambda' do
      expect(gchat_props[:create_channel]).to respond_to(:call)
    end

    it 'has channel_id lambda' do
      expect(gchat_props[:channel_id]).to respond_to(:call)
    end

    it 'has is_beta lambda' do
      expect(gchat_props[:is_beta]).to respond_to(:call)
    end

    it 'is_admin_bypass returns true' do
      expect(gchat_props[:is_admin_bypass].call).to be true
    end

    it 'enable_multi_arch returns false' do
      expect(gchat_props[:enable_multi_arch].call).to be false
    end
  end

  describe '.gchat_version' do
    let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }
    let(:base_params) { { installation_url: install_url } }

    before do
      @agent.make_current
    end

    it 'returns install version when is_admin_user is nil' do
      allow(Account.current).to receive(:gchat_app).and_return(double('gchat_app'))
      version = described_class.gchat_version(base_params.merge(is_admin_user: nil))
      expect(version).to eq(ServiceBot.gchat_install_version)
    end

    it 'returns install version when is_admin_user is true' do
      allow(Account.current).to receive(:gchat_app).and_return(double('gchat_app'))
      version = described_class.gchat_version(base_params.merge(is_admin_user: true))
      expect(version).to eq(ServiceBot.gchat_install_version)
    end

    it 'returns install version when gchat is not installed' do
      allow(Account.current).to receive(:gchat_app).and_return(nil)
      version = described_class.gchat_version(base_params.merge(is_admin_user: false))
      expect(version).to eq(ServiceBot.gchat_install_version)
    end

    it 'returns CurrentSpace version when non-admin and gchat already installed' do
      allow(Account.current).to receive(:gchat_app).and_return(double('gchat_app'))
      current_space = instance_double(ServiceBot::Gchat::CurrentSpace, version: '2')
      allow(ServiceBot::Gchat::CurrentSpace).to receive(:new).and_return(current_space)
      version = described_class.gchat_version(base_params.merge(is_admin_user: false))
      expect(version).to eq('2')
    end
  end

  describe '#gchat' do
    before do
      @agent.make_current
    end

    it 'returns install token from Freshchannel proxy' do
      allow_any_instance_of(Account).to receive(:gchat_app).and_return(nil)
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      response = described_class.new(params: input_params(:gchat)).call
      expect(response).to eq('some random token')
    end

    context '#version in payload' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'uses install version when user is an admin' do
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url, is_admin_user: true })).send('payload')
        expect(payload['version']).to eq(ServiceBot.gchat_install_version)
      end

      it 'uses install version when is_user_admin is nil' do
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['version']).to eq(ServiceBot.gchat_install_version)
      end

      it 'uses CurrentSpace version when non-admin and gchat installed' do
        allow(Account.current).to receive(:gchat_app).and_return(double('gchat_app'))
        current_space = instance_double(ServiceBot::Gchat::CurrentSpace, version: '3')
        allow(ServiceBot::Gchat::CurrentSpace).to receive(:new).and_return(current_space)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url, is_admin_user: false })).send('payload')
        expect(payload['version']).to eq('3')
      end
    end

    context 'payload channel metadata' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'sets channel_type to GCHAT' do
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['channel_type']).to eq('GCHAT')
      end

      it 'does not set enable_multi_arch' do
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['enable_multi_arch']).to be_nil
      end
    end

    context 'is_beta flag' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'is true when version exceeds GCHAT_STABLE_VERSION' do
        above_stable = (::ServiceBot::GCHAT_STABLE_VERSION.to_i + 1).to_s
        allow_any_instance_of(described_class).to receive(:version).and_return(above_stable)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['is_beta']).to be true
      end

      it 'is false when version equals GCHAT_STABLE_VERSION' do
        allow_any_instance_of(described_class).to receive(:version).and_return(::ServiceBot::GCHAT_STABLE_VERSION)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['is_beta']).to be false
      end

      it 'is false when version is below GCHAT_STABLE_VERSION' do
        below_stable = (::ServiceBot::GCHAT_STABLE_VERSION.to_i - 1).to_s
        allow_any_instance_of(described_class).to receive(:version).and_return(below_stable)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['is_beta']).to be false
      end
    end

    context 'is_admin bypass' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'overrides is_admin with is_admin_user param when true' do
        allow(User.current).to receive(:privilege?).with(:admin_tasks).and_return(false)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url, is_admin_user: true })).send('payload')
        expect(payload['is_admin']).to be true
      end

      it 'overrides is_admin with is_admin_user param when false' do
        allow(User.current).to receive(:privilege?).with(:admin_tasks).and_return(true)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url, is_admin_user: false })).send('payload')
        expect(payload['is_admin']).to be false
      end
    end

    context 'create_channel in payload' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'is true when gchat_app is not installed' do
        allow(Account.current).to receive(:gchat_app).and_return(nil)
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['create_channel']).to be true
      end

      it 'is false when gchat_app is already installed' do
        allow(Account.current).to receive(:gchat_app).and_return(double('gchat_app'))
        payload = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('payload')
        expect(payload['create_channel']).to be false
      end
    end

    context '#query_params' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'returns nil when gchat_app is not installed (create_channel is true)' do
        allow(Account.current).to receive(:gchat_app).and_return(nil)
        query_params = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('query_params')
        expect(query_params).to be_nil
      end

      it 'returns channel_id from CurrentSpace when gchat_app is installed' do
        allow(Account.current).to receive(:gchat_app).and_return(double('gchat_app'))
        current_space = instance_double(ServiceBot::Gchat::CurrentSpace, channel_id: 'ch_123')
        allow(ServiceBot::Gchat::CurrentSpace).to receive(:new).and_return(current_space)
        query_params = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('query_params')
        expect(query_params).to eq({ channel_id: 'ch_123', workspace_id: nil })
      end
    end

    context '#pod' do
      let(:install_url) { "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token" }

      it 'uses dev_pod in non-production environment' do
        expected_dev_pod = SERVICE_BOT_CONFIG[:freshchannel][:share_pod_name].presence || AppConfig[:base_domain][Rails.env]
        pod = described_class.new(params: input_params('gchat').merge({ installation_url: install_url })).send('pod')
        expect(pod).to eq(expected_dev_pod)
      end
    end
  end

  describe '#zoom' do
    it 'should render some random token' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(ActiveSupport::StringInquirer).to receive(:production?).and_return(true)
      @agent.make_current
      response = described_class.new(params: input_params(:zoom)).call
      expect(response).to be_equal('some random token')
    end
  end

  def msteams_installed_application
    application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
    @ms_config = { inputs: { app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094, version: 'V3' } }.with_indifferent_access
    FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
  end

  def slack_installed_application
    application_id = Integrations::Application.find_by(name: 'slack')&.id || 41
    @ms_config = { inputs: { app_name: 'slack', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094, version: '3' } }.with_indifferent_access
    FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
  end

  def input_params(channel_type)
    {
      channel_type: channel_type,
      redirect_url: '',
      request_id: SecureRandom.uuid,
      domain: @account.full_domain
    }
  end
end
