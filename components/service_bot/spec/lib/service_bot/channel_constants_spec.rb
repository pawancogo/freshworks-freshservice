# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ChannelConstants, type: :unit do
  describe 'GCHAT_EXT_CH_THREAD_ID_KEY' do
    it 'equals :ext_ch_thread_id' do
      expect(described_class::GCHAT_EXT_CH_THREAD_ID_KEY).to eq(:ext_ch_thread_id)
    end
  end

  describe 'CHANNEL_NAME' do
    it 'maps SLACK to :service_bot_slack' do
      expect(described_class::CHANNEL_NAME['SLACK']).to eq(:service_bot_slack)
    end

    it 'maps MS_TEAMS to :msteams' do
      expect(described_class::CHANNEL_NAME['MS_TEAMS']).to eq(:msteams)
    end

    it 'maps GCHAT to :service_bot_gchat' do
      expect(described_class::CHANNEL_NAME['GCHAT']).to eq(:service_bot_gchat)
    end
  end

  describe 'VA_METRICS_CHANNEL_NAME' do
    it 'maps service_bot_slack to :slack' do
      expect(described_class::VA_METRICS_CHANNEL_NAME['service_bot_slack']).to eq(:slack)
    end

    it 'maps msteams to :ms_teams' do
      expect(described_class::VA_METRICS_CHANNEL_NAME['msteams']).to eq(:ms_teams)
    end

    it 'maps service_bot_gchat to :gchat' do
      expect(described_class::VA_METRICS_CHANNEL_NAME['service_bot_gchat']).to eq(:gchat)
    end

    it 'supports indifferent access' do
      expect(described_class::VA_METRICS_CHANNEL_NAME[:service_bot_gchat]).to eq(:gchat)
    end
  end

  describe 'CHANNEL_HANDLER' do
    it 'maps service_bot_slack to Slack DmHandler' do
      expect(described_class::CHANNEL_HANDLER[:service_bot_slack]).to eq(ServiceBot::Slack::Notifications::DmHandler)
    end

    it 'maps msteams to Msteams GroupHandler' do
      expect(described_class::CHANNEL_HANDLER[:msteams]).to eq(ServiceBot::Msteams::Notifications::GroupHandler)
    end

    it 'maps service_bot_gchat to Gchat DmHandler' do
      expect(described_class::CHANNEL_HANDLER[:service_bot_gchat]).to eq(ServiceBot::Gchat::Notifications::DmHandler)
    end

    it 'supports indifferent access' do
      expect(described_class::CHANNEL_HANDLER['service_bot_gchat']).to eq(ServiceBot::Gchat::Notifications::DmHandler)
    end
  end

  describe 'AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID' do
    it 'maps SLACK to 27' do
      expect(described_class::AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID[:SLACK]).to eq(27)
    end

    it 'maps MS_TEAMS to 28' do
      expect(described_class::AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID[:MS_TEAMS]).to eq(28)
    end

    it 'maps support_portal to 29' do
      expect(described_class::AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID[:support_portal]).to eq(29)
    end

    it 'is frozen' do
      expect(described_class::AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID).to be_frozen
    end
  end

  describe 'ERRORS' do
    it 'contains SLACK error keys' do
      slack_errors = described_class::ERRORS[:SLACK]
      expect(slack_errors[:va_not_configured]).to eq('integrations.service_bot.slack.va_not_configured')
      expect(slack_errors[:unknown_user]).to eq('integrations.service_bot.slack.unknown_user')
      expect(slack_errors[:not_supported]).to eq('integrations.service_bot.slack.not_supported')
      expect(slack_errors[:test_mode_access_denied]).to eq('integrations.service_bot.test_mode_access_denied')
    end

    it 'contains MS_TEAMS error keys' do
      teams_errors = described_class::ERRORS[:MS_TEAMS]
      expect(teams_errors[:va_not_configured]).to eq('answer_bot.request_access_denied')
      expect(teams_errors[:unknown_user]).to eq('answer_bot.inactive_user')
      expect(teams_errors[:not_supported]).to eq('answer_bot.not_supported')
      expect(teams_errors[:try_again]).to eq('answer_bot.try_again')
      expect(teams_errors[:test_mode_access_denied]).to eq('integrations.service_bot.test_mode_access_denied')
    end

    it 'contains GCHAT error keys' do
      gchat_errors = described_class::ERRORS[:GCHAT]
      expect(gchat_errors[:va_not_configured]).to eq('integrations.service_bot.gchat.va_not_configured')
      expect(gchat_errors[:unknown_user]).to eq('integrations.service_bot.gchat.unknown_user')
      expect(gchat_errors[:not_supported]).to eq('integrations.service_bot.gchat.not_supported')
      expect(gchat_errors[:test_mode_access_denied]).to eq('integrations.service_bot.test_mode_access_denied')
    end

    it 'supports indifferent access' do
      expect(described_class::ERRORS['GCHAT'][:va_not_configured]).to eq('integrations.service_bot.gchat.va_not_configured')
    end
  end
end
