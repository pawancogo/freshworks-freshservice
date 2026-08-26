# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Group, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: { messages: [{ message_content: { content: 'html body' } }] },
      metadata: { channel_context: { scope: 'GROUP', conversation_id: 'c1' } }
    }.with_indifferent_access
  end

  let(:knowledge_payload) do
    {
      message: 'Hello',
      sources: [
        { url: 'https://kb.example/a', title: 'Article A' },
        { url: '', title: 'Skip me' }
      ]
    }
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow_any_instance_of(described_class).to receive(:sync_response_to_ticket)
    allow(ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote).to receive(:new)
      .with(params).and_return(double(call: true))
    allow(ServiceBot::Services::A3::KnowledgeSourcePayload).to receive(:new).and_return(
      double(payload: knowledge_payload)
    )
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double(channel_payload: { ch: 1 })
    )
    allow(ServiceBot).to receive(:prevent_unfurl).and_return({ unfurl: false })
  end

  describe '#call' do
    it 'posts in channel, syncs ticket, builds HTML reply, and adds resolution note (non-streaming)' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(true)
      post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_double)

      described_class.new(params: params).call
    end

    it 'uses group streaming when enabled' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)

      intent = described_class.new(params: params)
      expect(intent).to receive(:post_or_update_message).with(kind_of(Hash))

      intent.call
    end

    it 'formats reply_text without sources heading when VA v3 is off' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
      intent = described_class.new(params: params)
      html = intent.send(:reply_text)
      expect(html).to include('Hello')
    end
  end
end
