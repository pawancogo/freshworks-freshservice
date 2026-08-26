# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Group, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: {
        messages: [{ message_content: { content: 'body' }, service_item_data: { catalog_id: 1 } }]
      },
      metadata: {
        channel_context: {
          scope: 'GROUP',
          conversation_id: 'c1',
          markdown_text: 'md'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow(ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote).to receive(:new)
      .with(params).and_return(double(call: true))
    allow(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams).to receive(:new)
      .with(params: params).and_return(double(call: { k: 1 }))
  end

  describe '#call' do
    it 'posts to channel, syncs ticket, and generates resolution note (non-streaming)' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, channel_payload: { ch: 1 })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: 1 }).and_return(post_double)

      intent = described_class.new(params: params)
      expect(intent).to receive(:sync_response_to_ticket).with(bot: true, reply: anything)

      intent.call
    end

    it 'uses streaming when slack_group_streaming? is on' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new)
        .and_return(double(channel_payload: { ch: 2 }))

      intent = described_class.new(params: params)
      expect(intent).to receive(:post_or_update_message).with({ ch: 2 })
      expect(intent).to receive(:sync_response_to_ticket)
      expect(ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote).to receive(:new).and_return(double(call: true))

      intent.call
    end
  end
end
