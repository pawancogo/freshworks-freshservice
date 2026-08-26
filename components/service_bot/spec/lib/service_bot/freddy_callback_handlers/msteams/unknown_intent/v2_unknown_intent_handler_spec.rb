# frozen_string_literal: true

require 'spec_helper'
require_relative '../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler do
  include UnknownIntentParamsHelpers

  context 'when intent type is unknown' do
    it 'nlu intent is unknown in dm scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', scope: 'DM'))
      response_not_found.call
    end

    it 'nlu intent is unknown in group scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', scope: 'GROUP'))
      response_not_found.call
    end
  end
end
