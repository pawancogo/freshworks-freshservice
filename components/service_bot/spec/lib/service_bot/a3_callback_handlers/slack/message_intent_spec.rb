# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::MessageIntent, type: :unit do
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
      metadata: { channel_context: { scope: 'DM' } }
    }.with_indifferent_access
  end

  before { allow(Account).to receive(:current).and_return(instance_double(Account)) }

  it 'routes KNOWLEDGE_SOURCE when annotations include knowledge types' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:annotations] = [
      { type: 'solution_article', data: { id: 1 } }
    ]
    ks = instance_double(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent, call: :k)

    expect(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent).to receive(:new)
      .with(params: params).and_return(ks)

    described_class.new(params: params).call
  end

  it 'routes static SHOW_MY_TICKETS via StaticActionsIntent' do
    static = instance_double(ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent, call: :s)
    expect(ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent).to receive(:new)
      .with(params: base).and_return(static)

    described_class.new(params: base).call
  end

  it 'routes REQUIRE_ACTION via RequireActionIntent' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:message_source_type] = 'REQUIRE_ACTION'
    require_action = instance_double(ServiceBot::A3CallbackHandlers::Slack::RequireActionIntent, call: :r)

    expect(ServiceBot::A3CallbackHandlers::Slack::RequireActionIntent).to receive(:new)
      .with(params: params).and_return(require_action)

    described_class.new(params: params).call
  end

  it 'falls back to SimpleMessageIntent for unlisted message_source_type' do
    params = base.deep_dup
    params[:intent_params][:messages][0][:message_source_type] = 'CUSTOM'
    simple = instance_double(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent, call: :simp)

    expect(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent).to receive(:new).and_return(simple)

    described_class.new(params: params).call
  end
end
