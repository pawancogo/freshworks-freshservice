# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::AppConfigs, type: :unit do
  let(:account) { Account.current || @account }
  let(:service) { described_class.new }

  before do
    @account.make_current if defined?(@account)
  end

  describe '#call' do
    let(:gchat_installed_app) { instance_double(Integrations::InstalledApplication, configs: { 'virtual_agent' => true }.with_indifferent_access) }
    let(:current_space) { instance_double(ServiceBot::Gchat::CurrentSpace, upgrade_available?: false) }
    let(:feature_configs_result) { [{ name: 'virtual_agent', configs: {} }] }

    before do
      allow(account).to receive(:gchat_app).and_return(gchat_installed_app)
      allow(account).to receive(:channel_installation_disabled?).with(:service_bot_gchat).and_return(false)
      allow(account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow(account).to receive(:chat_ai_agent_deployed_channels).and_return(
        slack: false,
        msteams: false,
        gchat: false,
        support_portal: false
      )
      allow(ServiceBot::Gchat::CurrentSpace).to receive(:new).and_return(current_space)
      allow(ServiceBot::Gchat::FeatureConfigs).to receive_message_chain(:new, :call).and_return(feature_configs_result)
      stub_const('SERVICE_BOT_CONFIG', { gchat: { app_id: 'test-app-id' } })
    end

    it 'returns merged config_json and installation_info' do
      result = service.call

      expect(result).to include(
        upgrade_available: false,
        feature_configs: feature_configs_result,
        customize_url: 'https://chat.google.com/u/0/manage-bots?app=test-app-id',
        uninstall_in_progress: false,
        installed: true,
        virtual_agent_with_esm: true,
        ai_agent_deployed: false
      )
    end

    context 'when an ai agent is deployed on gchat' do
      before do
        allow(account).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: false,
          msteams: false,
          gchat: true,
          support_portal: false
        )
      end

      it 'returns ai_agent_deployed as true' do
        expect(service.call[:ai_agent_deployed]).to eq(true)
      end
    end

    context 'when gchat_app is not installed' do
      before do
        allow(account).to receive(:gchat_app).and_return(nil)
      end

      it 'returns empty config_json merged with installation_info' do
        result = service.call

        expect(result).to include(
          uninstall_in_progress: false,
          installed: false,
          virtual_agent_with_esm: true,
          ai_agent_deployed: false
        )
        expect(result).not_to have_key(:upgrade_available)
        expect(result).not_to have_key(:feature_configs)
        expect(result).not_to have_key(:customize_url)
      end
    end

    context 'when channel_installation_disabled? is true' do
      before do
        allow(account).to receive(:channel_installation_disabled?).with(:service_bot_gchat).and_return(true)
      end

      it 'returns uninstall_in_progress as true' do
        expect(service.call[:uninstall_in_progress]).to be true
      end
    end

    context 'when virtual_agent_with_esm? is false' do
      before do
        allow(account).to receive(:virtual_agent_with_esm?).and_return(false)
      end

      it 'returns virtual_agent_with_esm as false' do
        expect(service.call[:virtual_agent_with_esm]).to be false
      end
    end

    context 'when upgrade is available' do
      before do
        allow(current_space).to receive(:upgrade_available?).and_return(true)
      end

      it 'returns upgrade_available as true' do
        expect(service.call[:upgrade_available]).to be true
      end
    end
  end
end
