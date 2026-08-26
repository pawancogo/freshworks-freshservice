# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm do
  include UnknownIntentParamsHelpers

  before do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when nlu intent is unknown' do
    it 'intent is solution_articles in dm scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::NoSolutionArticles).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm.new(params: payload(intent: 'solution_articles', nlu_intent: 'unknown', scope: 'DM' ))
      response_not_found.call
    end

    it 'intent is service_items in dm scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::NoServiceItems).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm.new(params: payload(intent: 'service_items', nlu_intent: 'unknown', scope: 'DM'))
      response_not_found.call
    end

    it 'intent is hybrid in dm scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::NoHybridResults).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm.new(params: payload(intent: 'hybrid', nlu_intent: 'unknown', scope: 'DM'))
      response_not_found.call
    end

    it 'intent is not solution_articles, service_items, hybrid in dm scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::Default).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', scope: 'DM'))
      response_not_found.call
    end
  end
end
