# frozen_string_literal: true

require 'spec_helper'
require_relative '../smalltalk_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Group do
  include SmalltalkIntentPayloadHelper

  context 'when smalltalk intent is received from freddy' do
    it 'posts message to channel' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      smalltalk_intent = ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Group.new(params: payload(scope: 'GROUP'))
      payload = smalltalk_intent.send(:smalltalk_channel_payload)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      smalltalk_intent.call
      resp_values = payload.dig(:body)['MS_TEAMS']['text']
      expect(resp_values).to eq(payload(scope: 'GROUP')[:responses].first[:message_text])
    end
  end
end
