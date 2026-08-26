# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Dm, type: :unit do
  let(:slack_channel_context) do
    {
      scope: 'GROUP',
      conversation_id: 'cv',
      channel_type: 'SLACK'
    }
  end

  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: { messages: [{ message_content: { content: 'x' } }] },
      metadata: { channel_context: slack_channel_context },
      channel_context: slack_channel_context
    }.with_indifferent_access
  end

  let(:user) { instance_double(User, id: 42) }

  let(:account) do
    instance_double(
      Account,
      id: 1,
      slack_dm_thread_support?: true,
      va_summarize_enabled?: true,
      chat_ai_agent_studio_enabled?: false,
      mee_slack_streaming?: false,
      conversational_support_in_slack_channel?: false
    )
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(account).to receive(:bg_blacklists).and_return(nil)
    allow(Account).to receive(:current).and_return(account)
    allow(BaseRedis).to receive(:set_key_and_expiry)
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
    allow(ServiceBot).to receive(:prevent_unfurl).and_return({ unfurl: false })
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double(channel_payload: {}, dm_payload: { dm: 1 }, channel_ephemeral_payload: { ep: 1 })
    )
    payload_stub = instance_double(ServiceBot::Services::A3::KnowledgeSourcePayload, payload: { m: 1 })
    allow(ServiceBot::Services::A3::KnowledgeSourcePayload).to receive(:new).and_return(payload_stub)
  end

  describe '#call' do
    it 'runs channel DM redirect + knowledge DM flow when invoked from a group context' do
      described_class.new(params: params).call
    end

    it 'enqueues see-results worker unless conversational support summarization is on' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ExperienceHandler::PostAsyncMessageWorker,
        anything
      )

      described_class.new(params: params).call
    end

    it 'skips channel async button when conversational support + summarize enabled' do
      allow(account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      expect(SidekiqWorker).not_to receive(:enqueue)

      described_class.new(params: params).call
    end

    it 'writes VA scope data when group thread + dm thread + summarize' do
      store = instance_double(ServiceBot::VaContextSwitchDataStore, call: true)
      allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: params).and_return(store)
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('cv').and_return('ref-1')

      expect(store).to receive(:call)

      described_class.new(params: params).call
    end

    it 'posts knowledge payload via streaming when mee_slack_streaming is on' do
      allow(account).to receive(:mee_slack_streaming?).and_return(true)
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      intent = described_class.new(params: params)
      expect(intent).to receive(:post_or_update_message).with(
        hash_including(:options, :reference_id)
      )

      intent.call
    end

    it 'posts knowledge payload via streaming when only chat_ai_agent_studio is on' do
      allow(account).to receive(:mee_slack_streaming?).and_return(false)
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      intent = described_class.new(params: params)
      expect(intent).to receive(:post_or_update_message).with(
        hash_including(:options, :reference_id)
      )

      intent.call
    end

    context 'when scope is DM' do
      let(:slack_channel_context) do
        {
          scope: 'DM',
          conversation_id: 'cv-dm',
          channel_type: 'SLACK'
        }
      end

      it 'skips ask_user_to_check_dm post' do
        templates = []
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |kwargs|
          templates << kwargs[:template]
          double(channel_payload: {}, dm_payload: { dm: 1 }, channel_ephemeral_payload: { ep: 1 })
        end

        described_class.new(params: params).call

        expect(templates).not_to include(:simple_message)
      end

      it 'does not set VA scope switch metadata when dm thread support is disabled' do
        expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
        expect(ServiceBot).not_to receive(:va_scope_switch_ref_id)

        described_class.new(params: params).call
      end
    end
  end

end
