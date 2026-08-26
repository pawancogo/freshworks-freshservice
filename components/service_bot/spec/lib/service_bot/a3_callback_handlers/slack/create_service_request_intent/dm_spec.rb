# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Dm, type: :unit do
  let(:user) { instance_double(User) }
  let(:account) { instance_double(Account, id: 9_001, tickets: tickets_relation) }
  let(:tickets_relation) { instance_double('TicketsRelation') }

  let(:base_params) do
    {
      product_ticket_id: 'pt-1',
      channel_context: {
        user_email: 'agent@example.com',
        channel_type: 'SLACK',
        dm_thread_id: 'dm-1',
        channel_unique_id: 'cu-1'
      },
      metadata: {
        channel_context: {
          conversation_id: 'conv-1',
          markdown_text: '**note**'
        }
      },
      intent_params: {
        messages: [
          {
            message_content: { content: '<p>Created</p>' },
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
    allow(ServiceBot::A3::HtmlToPlainText).to receive(:sanitize).and_return('Created')
  end

  describe '#call' do
    let(:factory) { instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { dm: true }) }
    let(:post_message) { instance_double(ServiceBot::Actions::PostMessage, call: true) }

    context 'when no ticket is resolved from the action annotation' do
      before do
        allow(tickets_relation).to receive(:find_by).and_return(nil)
      end

      it 'posts a simple DM via PostMessage' do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new)
          .with(
            hash_including(
              template: :simple_message,
              template_params: { message: 'Created' }
            )
          ).and_return(factory)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { dm: true }).and_return(post_message)

        described_class.new(params: base_params).call
      end
    end

    context 'when ticket is resolved from the action annotation' do
      let(:ticket) { instance_double(Ticket) }
      let(:handler) do
        instance_double(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler, call: true)
      end
      let(:annotations) do
        [
          {
            type: 'action',
            status: 'COMPLETED',
            response: {
              body: {
                output: { result: { service_request: { id: '55' } } }
              }
            }
          }
        ]
      end

      before do
        allow(tickets_relation).to receive(:find_by).with(display_id: '55').and_return(ticket)
      end

      it 'delegates to A3 ConfirmationMessagePrivateHandler with merged params' do
        expect(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler)
          .to receive(:new)
          .with(
            params: hash_including(
              conversation_id: 'conv-1',
              query_text: '**note**',
              ticket: ticket
            )
          ).and_return(handler)

        described_class.new(params: base_params).call
      end
    end
  end

  describe '#service_request_data (alternate JSON shapes)' do
    def intent_with_body(body)
      ann = [{ type: 'action', status: 'COMPLETED', response: { body: body } }]
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = ann
      described_class.new(params: params)
    end

    it 'reads service_request from output.result.service_request' do
      intent = intent_with_body({ output: { result: { service_request: { id: 'primary' } } } })
      expect(intent.send(:service_request_data)).to eq('id' => 'primary')
    end

    it 'parses string response bodies via parse_json_body' do
      json = { output: { result: { service_request: { id: 'from-json' } } } }.to_json
      intent = intent_with_body(json)
      expect(intent.send(:service_request_data)).to eq('id' => 'from-json')
    end

    it 'uses the COMPLETED action annotation when multiple actions exist (PAUSED then COMPLETED)' do
      paused = {
        type: 'action',
        status: 'IN_PROGRESS',
        response: { body: { description: 'Requires user intervention' } }
      }
      completed = {
        type: 'action',
        status: 'COMPLETED',
        response: {
          body: { output: { result: { service_request: { id: '180' } } } }
        }
      }
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [paused, completed]
      intent = described_class.new(params: params)
      expect(intent.send(:service_request_data)).to eq('id' => '180')
    end
  end

  describe '#ticket' do
    it 'returns nil when service_request id is blank' do
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', status: 'COMPLETED', response: { body: { output: { result: { service_request: { id: nil } } } } } }
      ]
      expect(tickets_relation).not_to receive(:find_by)
      intent = described_class.new(params: params)
      expect(intent.send(:ticket)).to be_nil
    end

    it 'memoizes the resolved ticket' do
      ticket = instance_double(Ticket)
      params = base_params.deep_dup
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', status: 'COMPLETED', response: { body: { output: { result: { service_request: { id: '7' } } } } } }
      ]
      expect(tickets_relation).to receive(:find_by).with(display_id: '7').once.and_return(ticket)
      intent = described_class.new(params: params)
      expect(intent.send(:ticket)).to eq(ticket)
      expect(intent.send(:ticket)).to eq(ticket)
    end
  end
end
