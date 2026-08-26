# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent, type: :unit do
  let(:params) do
    {
      metadata: { channel_context: { scope: 'DM', conversation_id: 'c' } }
    }.with_indifferent_access
  end

  before { allow(Account).to receive(:current).and_return(instance_double(Account)) }

  it 'delegates to Slack StaticActions Dm in DM scope' do
    dm = instance_double(ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent::Dm, call: :done)
    expect(ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent::Dm).to receive(:new)
      .with(params: params).and_return(dm)

    expect(described_class.new(params: params).call).to eq(:done)
  end

  it 'delegates to Freddy group handler in channel scope' do
    params_g = params.deep_merge(metadata: { channel_context: { scope: 'GROUP' } }).with_indifferent_access
    grp = instance_double(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default, call: :g)

    expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default).to receive(:new)
      .with(params: params_g).and_return(grp)

    described_class.new(params: params_g).call
  end
end
