# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoHybridResults do
  include UnknownIntentParamsHelpers

  context 'when intent type is hybrid' do
    it 'no results are left after acl in group scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoHybridResults.new(params: payload(intent: 'hybrid', nlu_intent: 'keyword', scope: 'GROUP'), scope: 'GROUP')
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found.call
      unknown_intent_values = response_not_found.send(:values)
      expect(unknown_intent_values.keys).to eq(%i(feedback_meta feedback_controls message))
      expect(unknown_intent_values.dig(:message)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
    end
  end
end
