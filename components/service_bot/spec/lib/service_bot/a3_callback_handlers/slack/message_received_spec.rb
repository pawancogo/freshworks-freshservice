# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::MessageReceived, type: :unit do
  def slack_params(intent: 'MESSAGE')
    ActionController::Parameters.new(
      {
        intent: intent,
        product_ticket_id: '42',
        product_user_id: 1,
        intent_params: {
          messages: [{ message_content: { content: 'A3 body' }, message_source_type: 'UNKNOWN' }]
        },
        metadata: {
          channel_context: {
            channel_type: 'SLACK',
            event_type: 'message_received',
            scope: 'GROUP',
            markdown_text: 'user md',
            conversation_id: 'cc-1'
          }
        }
      }
    )
  end

  describe '#call' do
    before do
      allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
      allow(Account.current).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
    end

    it 'tracks metrics then delegates to the intent handler with merged top-level channel_context' do
      params = slack_params(intent: 'MESSAGE')
      ctx = params.dig(:metadata, :channel_context)
      merged_params = params.merge(channel_context: ctx)

      handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::MessageIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::MessageIntent).to receive(:new).with(params: merged_params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes FEEDBACK to FeedbackIntent' do
      params = slack_params(intent: 'FEEDBACK')
      ctx = params.dig(:metadata, :channel_context)
      merged_params = params.merge(channel_context: ctx)

      handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::FeedbackIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::FeedbackIntent).to receive(:new).with(params: merged_params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes CREATE_SERVICE_REQUEST to CreateServiceRequestIntent' do
      params = slack_params(intent: 'CREATE_SERVICE_REQUEST')
      ctx = params.dig(:metadata, :channel_context)
      merged_params = params.merge(channel_context: ctx)

      handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent).to receive(:new).with(params: merged_params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    context 'when mee_slack_auto_ticket_creation is enabled' do
      it 'builds Freddy-style params and runs group thread + auto-reply creators' do
        params = slack_params(intent: 'MESSAGE')
        freddy_hash = { channel_context: {}, responses: [] }

        allow(Account.current).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
        allow(ServiceBot::Services::A3::FreddyStyleParams).to receive(:build).with(params).and_return(freddy_hash)

        group_creator = instance_double(ServiceBot::Services::GroupThreadTicketCreator, call: true)
        reply_creator = instance_double(ServiceBot::Services::AutoTicketReplyCreator, call: true)
        expect(ServiceBot::Services::GroupThreadTicketCreator).to receive(:new).with(params: freddy_hash).and_return(group_creator)
        expect(ServiceBot::Services::AutoTicketReplyCreator).to receive(:new).with(params: freddy_hash).and_return(reply_creator)

        handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::MessageIntent, call: true)
        allow(ServiceBot::A3CallbackHandlers::Slack::MessageIntent).to receive(:new).and_return(handler)

        described_class.new(params: params).call
      end
    end
  end
end
