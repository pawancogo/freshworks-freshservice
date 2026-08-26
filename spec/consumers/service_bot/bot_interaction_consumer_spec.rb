# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::BotInteractionConsumer, type: :consumer do
  let(:account) { Account.fetch_by_id(1) }
  let(:consumer) { described_class.new }
  let(:channel_context) do
    {
      'rts_channel' => 'fs_va_on_portal_724_2050000093_test',
      'request_id' => 'a21cc77d-test',
      'fs_request_id' => '7fa53a16-test',
      'channel_type' => 'support_portal',
      'event_type' => 'message_received'
    }
  end
  let(:valid_payload) do
    {
      'tenant_accounts' => [
        { 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s }
      ],
      'model_properties' => {
        'channel_context' => channel_context
      }
    }
  end

  before do
    account.make_current
  end

  describe '#consume_message' do
    context 'when event is not bot_interaction' do
      before do
        consumer.instance_variable_set(:@event, 'other_event')
        consumer.instance_variable_set(:@payload, valid_payload)
      end

      it 'returns early without processing' do
        expect(Sharding).not_to receive(:select_shard_of)
        consumer.consume_message
      end
    end

    context 'when no valid tenant is found' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, {
          'tenant_accounts' => [{ 'tenant' => 'other_product', 'tenant_account_id' => '123' }]
        })
      end

      it 'logs warning and returns' do
        expect(Rails.logger).to receive(:warn).with(/No valid tenant found/)
        consumer.consume_message
      end
    end

    context 'when freshservice tenant exists after a non-matching tenant' do
      let(:freshservice_account_id) { '456' }

      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, {
          'tenant_accounts' => [
            { 'tenant' => 'other_product', 'tenant_account_id' => '123' },
            { 'tenant' => 'freshservice', 'tenant_account_id' => freshservice_account_id }
          ]
        })
        allow(Sharding).to receive(:select_shard_of).with(freshservice_account_id).and_yield
        allow(Account).to receive(:fetch_by_id).with(freshservice_account_id).and_return(nil)
      end

      it 'uses the matching freshservice tenant account_id' do
        expect(Sharding).to receive(:select_shard_of).with(freshservice_account_id).and_yield
        consumer.consume_message
      end
    end

    context 'when tenant_account_id is blank' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, {
          'tenant_accounts' => [{ 'tenant' => 'freshservice', 'tenant_account_id' => '' }]
        })
      end

      it 'logs warning and returns' do
        expect(Rails.logger).to receive(:warn).with('BotInteractionConsumer - tenant_account_id is blank')
        consumer.consume_message
      end
    end

    context 'when account is not found' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, {
          'tenant_accounts' => [{ 'tenant' => 'freshservice', 'tenant_account_id' => '999999' }]
        })
        allow(Sharding).to receive(:select_shard_of).with('999999').and_yield
        allow(Account).to receive(:fetch_by_id).with('999999').and_return(nil)
      end

      it 'logs warning and returns' do
        expect(Rails.logger).to receive(:warn).with(/Account not found/)
        consumer.consume_message
      end
    end

    context 'when feature is disabled' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, valid_payload)
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      end

      it 'does not dispatch loading event' do
        expect(ServiceBot::LoadingEvent).not_to receive(:new)
        consumer.consume_message
      end
    end

    context 'when channel_context is missing' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, {
          'tenant_accounts' => [{ 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s }],
          'model_properties' => {}
        })
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      end

      it 'does not dispatch loading event' do
        expect(ServiceBot::LoadingEvent).not_to receive(:new)
        consumer.consume_message
      end
    end

    context 'when channel_type is SLACK' do
      let(:slack_intent) { instance_double(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent) }
      let(:slack_payload) do
        valid_payload.deep_dup.tap do |p|
          p['model_properties']['channel_context'] = channel_context.merge(
            'channel_type' => 'SLACK',
            'scope' => 'DM',
            'channel_unique_id' => 'W123456',
            'channel_id' => 'C789'
          )
        end
      end

      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, slack_payload)
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent).to receive(:new).and_return(slack_intent)
        allow(slack_intent).to receive(:call)
      end

      it 'delegates to Freddy Slack loading intent (enqueue path)' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent).to receive(:new).with(
          params: hash_including(
            channel_context: hash_including('channel_type' => 'SLACK', 'scope' => 'DM')
          )
        ).and_return(slack_intent)
        expect(ServiceBot::LoadingEvent).not_to receive(:new)
        expect(slack_intent).to receive(:call)
        consumer.consume_message
      end
    end

    context 'when channel_type is MS_TEAMS' do
      let(:teams_intent) { instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent) }
      let(:teams_payload) do
        valid_payload.deep_dup.tap do |p|
          p['model_properties']['channel_context'] = channel_context.merge(
            'channel_type' => 'MS_TEAMS',
            'scope' => 'DM',
            'channel_unique_id' => 'tenant-teams'
          )
        end
      end

      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, teams_payload)
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent).to receive(:new).and_return(teams_intent)
        allow(teams_intent).to receive(:call)
      end

      it 'delegates to Freddy MS Teams loading intent (enqueue path)' do
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent).to receive(:new).with(
          params: hash_including(
            channel_context: hash_including('channel_type' => 'MS_TEAMS')
          )
        ).and_return(teams_intent)
        expect(ServiceBot::LoadingEvent).not_to receive(:new)
        expect(teams_intent).to receive(:call)
        consumer.consume_message
      end
    end

    context 'when channel_type is unsupported' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        unknown_payload = valid_payload.deep_dup
        unknown_payload['model_properties']['channel_context']['channel_type'] = 'GCHAT'
        consumer.instance_variable_set(:@payload, unknown_payload)
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      end

      it 'does not dispatch loading' do
        expect(ServiceBot::LoadingEvent).not_to receive(:new)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent).not_to receive(:new)
        consumer.consume_message
      end
    end

    context 'when all conditions are met' do
      let(:loading_event) { instance_double(ServiceBot::LoadingEvent) }
      let(:loading_intent) { instance_double(ServiceBot::A3CallbackHandlers::Portal::LoadingIntent) }

      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, valid_payload)
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_return(account)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(ServiceBot::LoadingEvent).to receive(:new).and_return(loading_event)
        allow(loading_event).to receive(:save_epoch)
        allow(ServiceBot::A3CallbackHandlers::Portal::LoadingIntent).to receive(:new).and_return(loading_intent)
        allow(loading_intent).to receive(:call)
      end

      it 'saves loading epoch and dispatches loading intent' do
        expect(loading_event).to receive(:save_epoch)
        expect(loading_intent).to receive(:call)
        consumer.consume_message
      end
    end

    context 'when an error occurs during processing' do
      before do
        consumer.instance_variable_set(:@event, 'bot_interaction')
        consumer.instance_variable_set(:@payload, valid_payload)
        allow(Sharding).to receive(:select_shard_of).with(account.id.to_s).and_yield
        allow(Account).to receive(:fetch_by_id).and_raise(StandardError.new('test error'))
      end

      it 'logs error and re-raises' do
        expect(Rails.logger).to receive(:error).with(/Processing failed: test error/)
        expect(Rails.logger).to receive(:error).with(/Backtrace:/)
        expect { consumer.consume_message }.to raise_error(StandardError, 'test error')
      end
    end
  end

  describe '#extract_tenant_data' do
    it 'returns nil when tenant_accounts is blank' do
      allow(consumer).to receive(:payload).and_return({ 'tenant_accounts' => [] })

      expect(consumer.send(:extract_tenant_data)).to be_nil
    end

    it 'returns freshservice tenant details when present' do
      freshservice_tenant = { 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s }
      allow(consumer).to receive(:payload).and_return({
        'tenant_accounts' => [
          { 'tenant' => 'other_product', 'tenant_account_id' => '123' },
          freshservice_tenant
        ]
      })

      expect(consumer.send(:extract_tenant_data)).to eq(freshservice_tenant)
    end

    it 'skips nil tenant entries and still finds freshservice tenant' do
      freshservice_tenant = { 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s }
      allow(consumer).to receive(:payload).and_return({
        'tenant_accounts' => [
          { 'tenant' => nil, 'tenant_account_id' => '100' },
          freshservice_tenant
        ]
      })

      expect(consumer.send(:extract_tenant_data)).to eq(freshservice_tenant)
    end
  end
end
