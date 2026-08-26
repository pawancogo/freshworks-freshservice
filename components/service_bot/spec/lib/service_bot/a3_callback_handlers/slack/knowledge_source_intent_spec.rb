# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent, type: :unit do
  let(:base_params) do
    {
      product_ticket_id: '1',
      intent_params: { messages: [{ message_content: { content: 'c' }, annotations: [] }] },
      metadata: { channel_context: { scope: 'DM', conversation_id: 'cx' } }
    }.with_indifferent_access
  end

  before { allow(Account).to receive(:current).and_return(instance_double(Account)) }

  it 'delegates to the DM handler for DM scope' do
    dm = instance_double(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Dm, call: :dm_ok)
    expect(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Dm).to receive(:new)
      .with(params: base_params).and_return(dm)

    expect(described_class.new(params: base_params).call).to eq(:dm_ok)
  end

  it 'routes to DM when group scope cites sensitive solution articles' do
    params = base_params.deep_merge(metadata: { channel_context: { scope: 'GROUP' } }).with_indifferent_access
    dm = instance_double(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Dm, call: :sens)

    expect_any_instance_of(described_class).to receive(:sensitive_solution_articles?).and_return(true)
    expect(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Dm).to receive(:new).and_return(dm)

    described_class.new(params: params).call
  end

  it 'delegates to group handler for non-sensitive group scope' do
    params = base_params.deep_merge(metadata: { channel_context: { scope: 'GROUP' } }).with_indifferent_access
    grp = instance_double(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Group, call: :g_ok)

    allow_any_instance_of(described_class).to receive(:sensitive_solution_articles?).and_return(false)
    expect(ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Group).to receive(:new).and_return(grp)

    described_class.new(params: params).call
  end
end
