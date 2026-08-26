# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Dm, type: :unit do
  let(:params) do
    {
      intent_params: { messages: [{ message_content: { content: '<p>Hi</p>' } }] },
      metadata: { channel_context: {} }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: { dm: 1 }))
  end

  it 'posts DM payload when mee_slack_streaming and chat_ai_agent_studio are disabled' do
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { dm: 1 }).and_return(double(call: true))

    described_class.new(params: params).call
  end

  it 'streams DM payload when mee_slack_streaming is enabled' do
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    intent = described_class.new(params: params)
    expect(intent).to receive(:post_or_update_message).with({ dm: 1 })

    intent.call
  end
end
