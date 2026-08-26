# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Group, type: :unit do
  let(:params) do
    {
      intent_params: { messages: [{ message_content: { content: '<p>Hi</p>' } }] },
      metadata: { channel_context: {} }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(channel_payload: { ch: 1 }))
  end

  it 'posts channel payload when slack_group_streaming is disabled' do
    allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: 1 }).and_return(double(call: true))

    described_class.new(params: params).call
  end

  it 'streams channel payload when slack_group_streaming is enabled' do
    allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
    intent = described_class.new(params: params)
    expect(intent).to receive(:post_or_update_message).with({ ch: 1 })

    intent.call
  end
end
