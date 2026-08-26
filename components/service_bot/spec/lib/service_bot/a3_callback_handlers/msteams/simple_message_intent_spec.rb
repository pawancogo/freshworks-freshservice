# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent, type: :unit do
  let(:params) do
    {
      metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account))
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  it 'delegates to SimpleMessageIntent::Dm in DM scope' do
    dm = instance_double(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Dm, call: :done)
    expect(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Dm).to receive(:new)
      .with(params: params).and_return(dm)

    expect(described_class.new(params: params).call).to eq(:done)
  end

  it 'delegates to SimpleMessageIntent::Group in GROUP scope' do
    params_g = params.deep_merge(metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams' } }).with_indifferent_access
    grp = instance_double(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Group, call: :g)

    expect(ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Group).to receive(:new)
      .with(params: params_g).and_return(grp)

    expect(described_class.new(params: params_g).call).to eq(:g)
  end
end
