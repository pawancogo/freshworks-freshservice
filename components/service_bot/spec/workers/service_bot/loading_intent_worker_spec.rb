# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::LoadingIntentWorker do

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def slack_params
    {
      'product': 'freshservice',
      'advice_callback_url': 'https://share-srh.freshttl.com/answer_bot/freddyintent',
      'account_id': Account.current.id,
      'query_text': 'vpn',
      'query_text_locale': 'en',
      'channel_product': 'SLACK',
      'channel_context': {
        'user_email': User.current.email,
        'fs_request_id': '775d6650-70f3-4a1c-a572-06b1f7746aff',
        'user_id': User.current.id,
        'channel_type': 'SLACK',
        'channel_id': '12345',
        'intent_preferences': {
          'solution_articles_enabled': true,
          'service_items_enabled': true
        }
      },
      'responses': [
        {
          'intent_type': 'loading'
        }
      ]
    }.with_indifferent_access
  end

  def msteams_params
    {
      'product': 'freshservice',
      'advice_callback_url': 'https://acmecorp.freshttl.com/answer_bot/freddy/intent',
      'account_id': Account.current.id,
      'query_text': 'laptop',
      'query_text_locale': 'en',
      'channel_type': 'chat',
      'channel_product': 'ms_teams',
      'channel_context': {
        'fs_request_id': '775d6650-70f3-4a1c-a572-06b1f7746aff',
        'user_id': User.current.id,
        'channel_params': {
          'metadata': {
            'requestTag': '0f859f83-ccaf-41db-aedb-2a19e7aa04a6'
          },
          'channelType': 'MS_TEAMS',
        }
      },
      'responses': [
        {
          'intent_type': 'loading'
        }
      ]
    }.with_indifferent_access
  end

  def gchat_params
    {
      'product': 'freshservice',
      'account_id': Account.current.id,
      'channel_context': {
        'fs_request_id': '775d6650-70f3-4a1c-a572-06b1f7746b00',
        'channel_type': 'GCHAT',
        'channel_unique_id': 'gchat-workspace-1',
        'user_email': User.current.email
      }
    }.with_indifferent_access
  end

  context 'when channel type is SLACK and streaming is enabled' do
    it 'calls Slack handler' do
      allow_any_instance_of(Account).to receive(:mee_slack_streaming?).and_return(true)
      slack_delay = ServiceBot.const_get('LOADING_DELAY_SLACK')
      allow_any_instance_of(ServiceBot::Slack::LoadingIntentHandler).to receive(:call).and_return('success')
      expect_any_instance_of(ServiceBot::LoadingIntentWorker).to receive(:sleep).with(slack_delay)
      expect(ServiceBot::LoadingIntentWorker.new.perform({ params: slack_params })).to eq('success')
    end
  end

  context 'when channel type is MS_TEAMS and streaming is enabled' do
    it 'calls Msteams handler' do
      allow_any_instance_of(Account).to receive(:mee_msteams_streaming?).and_return(true)
      teams_delay = ServiceBot.const_get('LOADING_DELAY_MS_TEAMS')
      allow_any_instance_of(ServiceBot::Msteams::LoadingIntentHandler).to receive(:call).and_return('success')
      expect_any_instance_of(ServiceBot::LoadingIntentWorker).to receive(:sleep).with(teams_delay)
      expect(ServiceBot::LoadingIntentWorker.new.perform({ params: msteams_params })).to eq('success')
    end
  end

  context 'when channel type is MS_TEAMS and streaming is disabled' do
    it 'calls Msteams handler' do
      allow_any_instance_of(Account).to receive(:mee_msteams_streaming?).and_return(false)
      teams_delay = ServiceBot.const_get('LOADING_DELAY')
      allow_any_instance_of(ServiceBot::Msteams::LoadingIntentHandler).to receive(:call).and_return('success')
      expect_any_instance_of(ServiceBot::LoadingIntentWorker).to receive(:sleep).with(teams_delay)
      expect(ServiceBot::LoadingIntentWorker.new.perform({ params: msteams_params })).to eq('success')
    end
  end

end
