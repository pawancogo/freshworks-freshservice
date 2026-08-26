# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent, type: :unit do
  let(:params) do
    {
      intent_params: { messages: [{ message_content: { content: 'Hello' } }] },
      metadata: { channel_context: { scope: 'GROUP' } }
    }.with_indifferent_access
  end

  before { allow(Account).to receive(:current).and_return(instance_double(Account)) }

  it 'delegates to Group handler when scope maps to GROUP' do
    grp = instance_double(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Group, call: true)
    expect(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Group).to receive(:new)
      .with(params: params).and_return(grp)

    described_class.new(params: params).call
  end

  it 'delegates to Dm handler when scope maps to DM' do
    dm_params = params.deep_merge(metadata: { channel_context: { scope: 'DM' } }).with_indifferent_access
    dm = instance_double(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Dm, call: true)

    expect(ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Dm).to receive(:new)
      .with(params: dm_params).and_return(dm)

    described_class.new(params: dm_params).call
  end
end
