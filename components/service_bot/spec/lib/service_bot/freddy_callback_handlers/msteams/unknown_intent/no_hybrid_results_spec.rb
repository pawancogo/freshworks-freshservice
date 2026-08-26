# frozen_string_literal: true

require 'spec_helper'
require_relative '../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoHybridResults do
  include UnknownIntentParamsHelpers

  context 'when intent type is hybrid' do
    it 'no results are left after acl' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoHybridResults.new(params: payload(intent: 'hybrid', nlu_intent: 'keyword'), scope: 'DM')
      payload = response_not_found.send(:post_results_not_found_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once

      response_not_found.call
      unknown_intent_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(unknown_intent_values.keys).to eq(%i(account_domain feedback_meta no_result raise_a_ticket search_more_on_portal))
      expect(unknown_intent_values.dig(:feedback_meta).keys).to eq(%i(account_id trace_id is_helpful query_text keyword_query search_on_portal_url scope conversation_id raise_ticket place_request_action_id account_domain event_type))
      expect(unknown_intent_values.dig(:no_result)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
    end
  end
end
