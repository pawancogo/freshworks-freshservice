# frozen_string_literal: true
require 'spec_helper'
RSpec.describe VirtualAgentConfig do
  describe '#intent_supported?' do
    context 'when virutal_agent is true and app is slack' do
      it 'returns intent_supported' do
        slack_app = double('Integrations::InstalledApplication', configs:  { 'virtual_agent' => true })
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
        expect(VirtualAgentConfig.new(user: @agent, channel: :service_bot_slack, config_type: :intents, config_name: :static_actions, options: {intent_action: 'educate_user'}).supported?).to eq(true)
      end
    end

    context 'when virutal_agent is true and app is ms_teams' do
      it 'returns intent_supported' do
        msteams_app = double('Integrations::InstalledApplication', configs: { inputs: { 'ml_suggestions' => true } })
        allow(Account.current).to receive(:installed_app_data).with(:msteams).and_return(msteams_app)
        expect(VirtualAgentConfig.new(user: @agent, channel: :msteams, config_type: :intents, config_name: :static_actions, options: {intent_action: 'educate_user'}).supported?).to eq(nil)
      end
    end

    context 'when virtual_agent is true and app is service_bot_gchat' do
      it 'returns intent_supported' do
        gchat_app = double('Integrations::InstalledApplication', configs: { 'virtual_agent' => true })
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app)
        result = VirtualAgentConfig.new(
          user: @agent, channel: :service_bot_gchat, config_type: :intents,
          config_name: :static_actions, options: { intent_action: 'educate_user' }
        ).supported?
        expect(result).to eq(true)
      end
    end

    context 'when virtual_agent is false and app is service_bot_gchat' do
      it 'returns false' do
        gchat_app = double('Integrations::InstalledApplication', configs: { 'virtual_agent' => false })
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app)
        result = VirtualAgentConfig.new(
          user: @agent, channel: :service_bot_gchat, config_type: :intents,
          config_name: :static_actions, options: { intent_action: 'educate_user' }
        ).supported?
        expect(result).to be_falsey
      end
    end
  end

  describe 'CHANNEL_PRIVILEGE_MAP' do
    it 'includes service_bot_gchat mapped to ServiceBotGchat' do
      expect(described_class::CHANNEL_PRIVILEGE_MAP[:service_bot_gchat]).to eq(VirtualAgentConfig::ServiceBotGchat)
    end
  end

  describe 'ServiceBotGchat' do
    let(:gchat_configs) do
      {
        'virtual_agent' => true,
        'notifications' => {
          'ticket_status_change' => true,
          'ticket_reply' => true,
          'ticket_confirmation' => true,
          'ticket_survey' => false
        }
      }
    end
    let(:gchat_app) { double('Integrations::InstalledApplication', configs: gchat_configs) }

    before do
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app)
    end

    describe '.application' do
      it 'returns the installed gchat application' do
        expect(VirtualAgentConfig::ServiceBotGchat.application).to eq(gchat_app)
      end
    end

    describe '.virtual_agent_toggle_enabled?' do
      it 'returns true when virtual_agent config is true' do
        expect(VirtualAgentConfig::ServiceBotGchat.virtual_agent_toggle_enabled?).to be true
      end

      it 'returns false when virtual_agent config is false' do
        gchat_app_disabled = double('Integrations::InstalledApplication', configs: { 'virtual_agent' => false })
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app_disabled)
        expect(VirtualAgentConfig::ServiceBotGchat.virtual_agent_toggle_enabled?).to be false
      end
    end

    describe '.notification_supported?' do
      it 'returns true for a supported notification config' do
        result = VirtualAgentConfig::ServiceBotGchat.notification_supported?(
          :ticket_status_change, :requester, { type: :requester_notification }
        )
        expect(result).to be true
      end

      it 'returns false when group_notify is true' do
        result = VirtualAgentConfig::ServiceBotGchat.notification_supported?(
          :ticket_status_change, :requester, { type: :requester_notification, group_notify: true }
        )
        expect(result).to be false
      end

      it 'returns false for an unsupported notification config' do
        result = VirtualAgentConfig::ServiceBotGchat.notification_supported?(
          :ticket_survey, :requester, { type: :requester_notification }
        )
        expect(result).to be_falsey
      end
    end

    describe '.channel_config' do
      it 'digs the config from VIRTUAL_AGENT_CONFIG_MATRIX for service_bot_gchat' do
        result = VirtualAgentConfig::ServiceBotGchat.channel_config(:ticket_status_change, { type: :requester_notification })
        expect(result).to eq(:ticket_status_change)
      end

      it 'returns nil for unknown config_name' do
        result = VirtualAgentConfig::ServiceBotGchat.channel_config(:nonexistent, { type: :requester_notification })
        expect(result).to be_nil
      end
    end

    describe '.notification_configs' do
      it 'returns the notifications hash from configs' do
        result = VirtualAgentConfig::ServiceBotGchat.notification_configs
        expect(result).to eq(gchat_configs['notifications'].deep_symbolize_keys)
      end
    end
  end

  describe 'notification_supported? via supported?' do
    context 'when channel is service_bot_gchat with requester notification' do
      it 'returns true for ticket_reply' do
        gchat_app = double('Integrations::InstalledApplication', configs: {
          'virtual_agent' => true,
          'notifications' => { 'ticket_reply' => true }
        })
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app)
        result = VirtualAgentConfig.new(
          user: @agent, channel: :service_bot_gchat, config_type: :notifications,
          config_name: :ticket_reply, options: { type: :requester_notification }
        ).supported?
        expect(result).to be true
      end
    end
  end
end
