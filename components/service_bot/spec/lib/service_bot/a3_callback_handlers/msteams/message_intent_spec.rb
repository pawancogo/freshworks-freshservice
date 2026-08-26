# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::MessageIntent, type: :unit do
  let(:base) do
    {
      product_ticket_id: '1',
      intent_params: {
        messages: [
          {
            message_content: { content: 'c' },
            message_source_type: 'SHOW_MY_TICKETS'
          }
        ]
      },
      metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account))
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  it 'routes KNOWLEDGE_SOURCE when annotations include knowledge types' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:annotations] = [
      { type: 'solution_article', data: { id: 1 } }
    ]
    ks = instance_double(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent, call: :k)

    expect(ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent).to receive(:new)
      .with(params: params).and_return(ks)

    described_class.new(params: params).call
  end

  it 'routes SHOW_MY_TICKETS to StaticActions::ShowMyTickets' do
    handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyTickets, call: :s)
    expect(ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyTickets).to receive(:new)
      .with(params: base).and_return(handler)

    described_class.new(params: base).call
  end

  it 'routes SHOW_SPECIFIC_TICKET to StaticActions::ShowSpecificTicket' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:message_source_type] = 'SHOW_SPECIFIC_TICKET'
    handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowSpecificTicket, call: :t)

    expect(ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowSpecificTicket).to receive(:new)
      .with(params: params).and_return(handler)

    described_class.new(params: params).call
  end

  it 'routes SHOW_MY_APPROVALS to StaticActions::ShowMyApprovals' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:message_source_type] = 'SHOW_MY_APPROVALS'
    handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyApprovals, call: :a)

    expect(ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyApprovals).to receive(:new)
      .with(params: params).and_return(handler)

    described_class.new(params: params).call
  end

  it 'defaults to SimpleMessageIntent when message_source_type is absent' do
    params = base.deep_dup
    params[:intent_params][:messages][0].delete(:message_source_type)
    simple = instance_double(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent, call: :simp)

    expect(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent).to receive(:new).with(params: params).and_return(simple)

    described_class.new(params: params).call
  end

  it 'falls back to SimpleMessageIntent for unlisted message_source_type' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:message_source_type] = 'CUSTOM'
    simple = instance_double(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent, call: :simp)

    expect(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent).to receive(:new).with(params: params).and_return(simple)

    described_class.new(params: params).call
  end
end
