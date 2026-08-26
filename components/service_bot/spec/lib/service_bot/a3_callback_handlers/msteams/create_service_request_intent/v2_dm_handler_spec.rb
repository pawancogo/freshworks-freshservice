# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V2DmHandler, type: :unit do
  let(:user) { instance_double(User) }
  let(:account) do
    instance_double(
      Account,
      id: 9_001,
      tickets: tickets_relation,
      mee_msteams_streaming?: false,
      mee_msteams_copilot_dm?: false
    )
  end
  let(:tickets_relation) { instance_double('TicketsRelation') }

  let(:base_params) do
    {
      product_ticket_id: 'pt-1',
      channel_context: {
        user_email: 'agent@example.com',
        channel_type: 'ms_teams',
        channel_unique_id: 'cu-1'
      },
      metadata: {
        channel_context: {
          conversation_id: 'conv-1',
          markdown_text: '**note**',
          channel_type: 'ms_teams',
          user_email: 'agent@example.com',
          channel_unique_id: 'cu-1'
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

  it 'inherits directly from BaseIntent (no shared Dm base) and includes CreateServiceRequestIntentHelper' do
    expect(described_class.superclass).to eq(ServiceBot::A3CallbackHandlers::BaseIntent)
    expect(described_class.ancestors).to include(ServiceBot::A3CallbackHandlers::CreateServiceRequestIntentHelper)
  end

  describe '#confirmation_handler_params' do
    let(:ticket) { instance_double(Ticket) }
    let(:handler) { described_class.new(params: base_params) }

    before do
      allow(handler).to receive(:ticket).and_return(ticket)
    end

    it 'merges @params with conversation_id, query_text, and ticket' do
      merged = handler.send(:confirmation_handler_params)
      expect(merged).to include(
        conversation_id: 'conv-1',
        query_text: '**note**',
        ticket: ticket,
        product_ticket_id: 'pt-1'
      )
    end
  end

  describe '#call' do
    let(:factory) { instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { dm: true }) }
    let(:post_message) { instance_double(ServiceBot::Actions::PostMessage, call: true) }

    context 'when no ticket is resolved from the action annotation' do
      before do
        allow(tickets_relation).to receive(:find_by).and_return(nil)
      end

      it 'posts a simple :simple_message_msteams DM via V2 PostMessage' do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(
            template: :simple_message_msteams,
            template_params: { message: 'Created', weight: 'Default' }
          )
        ).and_return(factory)

        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { dm: true }).and_return(post_message)
        expect(ServiceBot::Actions::V1::PostMessage).not_to receive(:new)

        described_class.new(params: base_params).call
      end
    end

    context 'when mee_msteams_streaming is enabled and a stream entity id exists' do
      let(:streaming_params) do
        base_params.deep_merge(channel_context: { fs_request_id: 'fs-abc' })
      end
      let(:factory) { instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_streaming_payload: { stream: true }) }

      before do
        allow(tickets_relation).to receive(:find_by).and_return(nil)
        allow(account).to receive(:mee_msteams_streaming?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('sid-1')
        allow(BaseRedis).to receive(:remove_key)
      end

      it 'posts using teams_streaming_payload via V2 PostMessage' do
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(
            template: :simple_message_msteams,
            template_params: { message: 'Created', weight: 'Default' },
            context: hash_including(stream_id: 'sid-1')
          )
        ).and_return(factory)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { stream: true }).and_return(post_message)

        described_class.new(params: streaming_params).call
      end
    end

    context 'when ticket is resolved from the action annotation' do
      let(:ticket) { instance_double(Ticket) }
      let(:handler) do
        instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler, call: true)
      end
      let(:annotations) do
        [
          {
            type: 'action',
            status: 'completed',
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

      it 'delegates to A3 ConfirmationMessagePrivateHandler with merged confirmation_handler_params' do
        expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler)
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
end
