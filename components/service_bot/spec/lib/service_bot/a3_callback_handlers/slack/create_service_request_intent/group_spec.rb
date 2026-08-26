# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Group, type: :unit do
  let(:user) { instance_double(User) }
  let(:account) { instance_double(Account, id: 9_002, tickets: tickets_relation) }
  let(:tickets_relation) { instance_double('TicketsRelation') }

  let(:base_params) do
    {
      product_ticket_id: 'pt-1',
      channel_context: {
        user_email: 'agent@example.com',
        channel_type: 'SLACK',
        channel_unique_id: 'cu-1',
        ext_channel_id: 'ext-1'
      },
      metadata: {
        channel_context: {
          conversation_id: 'conv-1',
          markdown_text: '**group note**'
        }
      },
      intent_params: {
        messages: [
          {
            message_content: { content: '<p>SR in channel</p>' },
            annotations: annotations
          }
        ]
      }
    }.with_indifferent_access
  end

  let(:annotations) { [] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(ServiceBot::A3::HtmlToPlainText).to receive(:sanitize).and_return('SR in channel')
  end

  describe '#call' do
    let(:factory) { instance_double(ServiceBot::Actions::MessagePayloadFactory, channel_payload: { ch: true }) }
    let(:post_message) { instance_double(ServiceBot::Actions::PostMessage, call: true) }

    context 'when no ticket is resolved and slack_group_streaming is enabled' do
      before do
        allow(tickets_relation).to receive(:find_by).and_return(nil)
        allow(account).to receive(:slack_group_streaming?).and_return(true)
      end

      it 'uses post_or_update_message with channel payload' do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new)
          .with(
            hash_including(
              template: :simple_message,
              template_params: { message: 'SR in channel' }
            )
          ).and_return(factory)
        intent = described_class.new(params: base_params)
        expect(intent).to receive(:post_or_update_message).with({ ch: true })

        intent.call
      end
    end

    context 'when no ticket is resolved and slack_group_streaming is disabled' do
      before do
        allow(tickets_relation).to receive(:find_by).and_return(nil)
        allow(account).to receive(:slack_group_streaming?).and_return(false)
      end

      it 'posts via PostMessage' do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: true }).and_return(post_message)

        described_class.new(params: base_params).call
      end
    end

    context 'when ticket is resolved from the action annotation' do
      let(:ticket) { instance_double(Ticket) }
      let(:handler) do
        instance_double(ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler, call: true)
      end
      let(:annotations) do
        [
          {
            type: 'action',
            status: 'COMPLETED',
            response: {
              body: {
                output: { result: { service_request: { id: 101 } } }
              }
            }
          }
        ]
      end

      before do
        allow(tickets_relation).to receive(:find_by).with(display_id: 101).and_return(ticket)
      end

      it 'delegates to ConfirmationMessagePublicHandler with merged params' do
        expect(ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler)
          .to receive(:new)
          .with(
            params: hash_including(
              conversation_id: 'conv-1',
              query_text: '**group note**',
              ticket: ticket
            )
          ).and_return(handler)

        described_class.new(params: base_params).call
      end
    end
  end

  describe '#service_request_data' do
    it 'reads service_request from output.result only (group shape)' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', status: 'COMPLETED', response: { body: { output: { result: { service_request: { id: 3 } } } } } }
      ]
      intent = described_class.new(params: params)
      expect(intent.send(:service_request_data)).to eq('id' => 3)
    end

    it 'parses string response bodies via parse_json_body' do
      json = { output: { result: { service_request: { id: 'g-json' } } } }.to_json
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', status: 'COMPLETED', response: { body: json } }
      ]
      intent = described_class.new(params: params)
      expect(intent.send(:service_request_data)).to eq('id' => 'g-json')
    end
  end

  describe '#ticket' do
    it 'returns nil when service_request id is blank' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', status: 'COMPLETED', response: { body: { output: { result: { service_request: {} } } } } }
      ]
      expect(tickets_relation).not_to receive(:find_by)
      intent = described_class.new(params: params)
      expect(intent.send(:ticket)).to be_nil
    end

    it 'looks up ticket by id and memoizes' do
      ticket = instance_double(Ticket)
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', status: 'COMPLETED', response: { body: { output: { result: { service_request: { id: 88 } } } } } }
      ]
      expect(tickets_relation).to receive(:find_by).with(display_id: 88).once.and_return(ticket)
      intent = described_class.new(params: params)
      expect(intent.send(:ticket)).to eq(ticket)
      expect(intent.send(:ticket)).to eq(ticket)
    end
  end
end
