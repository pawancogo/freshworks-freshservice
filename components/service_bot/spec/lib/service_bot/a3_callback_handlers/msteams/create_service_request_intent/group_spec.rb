# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::Group, type: :unit do
  let(:user) { instance_double(User) }
  let(:account) { instance_double(Account, id: 9_002, tickets: tickets_relation) }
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
    let(:factory) { instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { ch: true }) }
    let(:post_message) { instance_double(ServiceBot::Actions::PostMessage, call: true) }

    context 'when no ticket is resolved from the action annotation' do
      before do
        allow(tickets_relation).to receive(:find_by).and_return(nil)
      end

      it 'posts via PostMessage with channel payload' do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new)
          .with(
            hash_including(
              template: :simple_message_msteams,
              template_params: { message: 'SR in channel', weight: 'Default' }
            )
          ).and_return(factory)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: true }).and_return(post_message)

        described_class.new(params: base_params).call
      end
    end

    context 'when ticket is resolved from the action annotation' do
      let(:ticket) { instance_double(Ticket) }
      let(:handler) do
        instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler, call: true)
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
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler)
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
end
