# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V1DmHandler, type: :unit do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope: 'DM')
    {
      'product': 'freshservice',
      'account_id': '1',
      'query_text': 'i need adobe access',
      'conversation_id': '9c5b78ac-ccc6-48cc-808e-2b3915fb199d',
      'channel_context': {
        'user_email': 'sample@freshservice.com',
        'account_id': 1,
        'fs_request_id': 'cf76327b-2992-4d87-8af5-383ef3c72786',
        'user_id': 47270,
        'scope': scope,
        'channel_type': 'MS_TEAMS',
        'channel_unique_id': 'tenant-1'
      },
      'metadata': {
        'channel_context': { 'scope': scope, 'channel_type': 'ms_teams', 'channel_unique_id': 'tenant-1' }
      },
      'intent_params': {
        'messages': [
          { 'message_content': { 'content': 'placeholder' }, 'annotations': [] }
        ]
      },
      'responses': [
        { 'message_text': 'multi-turn message text' }
      ]
    }.with_indifferent_access
  end

  it 'inherits from BaseIntent' do
    expect(described_class.superclass).to eq(ServiceBot::A3CallbackHandlers::BaseIntent)
  end

  describe '#call' do
    let(:built_payload) { { 'channelId' => 1234, 'override' => { 'MS_TEAMS' => {} } } }
    let(:payload_factory) { instance_double(ServiceBot::Message::PayloadFactory, call: built_payload) }

    it 'posts the V1 simple_message_text payload via V1 PostMessage' do
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        template: :simple_message_text,
        values: { message: 'multi-turn message text', show_button: false },
        to: 'sample@freshservice.com',
        params: anything
      ).and_return(payload_factory)

      post_message = instance_double(ServiceBot::Actions::V1::PostMessage, call: true)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built_payload).and_return(post_message)

      described_class.new(params: params).call
    end

    it 'never routes through the V2 PostMessage action' do
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(payload_factory)
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    # V1 MS Teams accounts intentionally bypass GROUP→DM context-switch:
    # no channel hint and no FreddyContextSwitchEvent dispatch.
    it 'does NOT post a channel hint or fire FreddyContextSwitchEvent in GROUP scope (no context-switch on V1)' do
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(payload_factory)

      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).once.and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params(scope: 'GROUP')).call
    end
  end

  describe '#message' do
    it 'returns the message_text from the first response, with newlines doubled' do
      p = params
      p[:responses] = [{ 'message_text' => "line one\nline two" }]
      expect(described_class.new(params: p).send(:message)).to eq("line one\n\nline two")
    end
  end
end
