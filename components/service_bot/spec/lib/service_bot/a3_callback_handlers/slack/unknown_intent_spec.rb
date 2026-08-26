# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::UnknownIntent, type: :unit do
  let(:params) do
    {
      intent_params: { messages: [{ message_content: { content: 'x' } }] },
      metadata: { channel_context: { scope: 'GROUP' } }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double(channel_payload: { ch: 1 }, dm_payload: { dm: 1 })
    )
  end

  it 'uses channel payload for group scope (non-streaming)' do
    allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: 1 }).and_return(double(call: true))

    described_class.new(params: params).call
  end

  it 'streams when slack_group_streaming is on' do
    allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
    intent = described_class.new(params: params)
    expect(intent).to receive(:post_or_update_message).with({ ch: 1 })

    intent.call
  end

  it 'uses DM payload when not group scope' do
    p = params.deep_merge(metadata: { channel_context: { scope: 'DM' } }).with_indifferent_access
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { dm: 1 }).and_return(double(call: true))

    described_class.new(params: p).call
  end

  it 'streams DM payload when DM scope and mee_slack_streaming is on' do
    p = params.deep_merge(metadata: { channel_context: { scope: 'DM' } }).with_indifferent_access
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    intent = described_class.new(params: p)
    expect(intent).to receive(:post_or_update_message).with({ dm: 1 })

    intent.call
  end

  it 'streams DM payload when DM scope and only chat_ai_agent_studio is on' do
    p = params.deep_merge(metadata: { channel_context: { scope: 'DM' } }).with_indifferent_access
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    intent = described_class.new(params: p)
    expect(intent).to receive(:post_or_update_message).with({ dm: 1 })

    intent.call
  end
end
