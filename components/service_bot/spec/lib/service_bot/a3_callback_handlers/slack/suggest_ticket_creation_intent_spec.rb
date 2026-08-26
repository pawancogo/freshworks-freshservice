# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::SuggestTicketCreationIntent, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: {
        ticket_summary: { subject: 'S', description: 'D' },
        messages: [{ message_content: { content: 'x' } }]
      },
      metadata: {
        channel_context: {
          scope: 'GROUP',
          conversation_id: 'conv-42'
        }
      }
    }.with_indifferent_access
  end

  before { allow(Account).to receive(:current).and_return(instance_double(Account)) }

  it 'stores ticket summary in Redis when summary and conversation_id present' do
    handler = instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true)
    expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).with(
      hash_including(
        params: hash_including(
          context: { conversation_id: 'conv-42' },
          messages: hash_including(subject: 'S', conversation_summary: 'D')
        )
      )
    ).and_return(handler)

    grp = instance_double(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket, call: :done)
    expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket).to receive(:new)
      .and_return(grp)

    described_class.new(params: params).call
  end

  it 'skips redis storage when ticket_summary is blank' do
    p = params.deep_dup
    p[:intent_params][:ticket_summary] = nil

    expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).not_to receive(:new)
    dm = instance_double(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket, call: true)
    allow(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket).to receive(:new).and_return(dm)

    described_class.new(params: p).call
  end

  it 'delegates to DM handler in non-group scope' do
    p = params.deep_dup
    p[:metadata][:channel_context][:scope] = 'DM'

    allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).and_return(double(call: true))

    dm = instance_double(ServiceBot::A3CallbackHandlers::Slack::SuggestTicketCreationIntent::Dm, call: :from_dm)
    expect(ServiceBot::A3CallbackHandlers::Slack::SuggestTicketCreationIntent::Dm).to receive(:new).and_return(dm)

    described_class.new(params: p).call
  end
end
