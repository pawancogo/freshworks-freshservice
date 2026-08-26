# frozen_string_literal: true

require 'spec_helper'
require_relative 'static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler do
  include StaticActionsIntentPayloadHelper
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  context 'when static action intent is received from freddy' do
    it 'posts message to channel' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      static_actions_intent = ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler.new(params: payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once

      static_actions_intent.call
    end
  end
end
