# frozen_string_literal: true

require 'spec_helper'
require_relative '../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoSolutionArticles do
  include UnknownIntentParamsHelpers

  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  context 'when intent type is unknown' do
    it 'nlu_intent is solution_articles' do
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoSolutionArticles.new(params: payload(intent: 'unknown', nlu_intent: 'solution_articles'), scope: 'DM')
      payload = response_not_found.send(:post_results_not_found_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
      response_not_found.call
      unknown_intent_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(response_not_found).to have_received(:conv_summary_from_freddy).once
      expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: payload(intent: 'unknown', nlu_intent: 'solution_articles')).once
      expect(unknown_intent_values.keys).to eq(%i(account_domain feedback_meta no_result search_service_item raise_a_ticket search_for_service_item search_more_on_portal level_one show_button message))
      expect(unknown_intent_values.dig(:feedback_meta).keys).to eq(%i(account_id trace_id is_helpful query_text keyword_query search_on_portal_url scope conversation_id raise_ticket place_request_action_id account_domain event_type))
      expect(unknown_intent_values.dig(:no_result)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
    end
  end

  context 'when intent type is solution articles' do
    it 'after acl no articles are left' do
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoSolutionArticles.new(params: payload(intent: 'solution_articles', nlu_intent: 'keyword'), scope: 'DM')
      payload = response_not_found.send(:post_results_not_found_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once

      response_not_found.call
      unknown_intent_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(unknown_intent_values.keys).to eq(%i(account_domain feedback_meta no_result search_service_item raise_a_ticket search_for_service_item search_more_on_portal level_one show_button message))
      expect(unknown_intent_values.dig(:feedback_meta).keys).to eq(%i(account_id trace_id is_helpful query_text keyword_query search_on_portal_url scope conversation_id raise_ticket place_request_action_id account_domain event_type))
      expect(unknown_intent_values.dig(:no_result)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
      expect(unknown_intent_values.dig(:level_one)).to be true
    end
  end

  context 'when va_summarize is enabled' do
    it 'renders simple_message_text' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoSolutionArticles.new(params: payload(intent: 'service_items', nlu_intent: 'keyword'), scope: 'DM')
      response_not_found.call
      expect(response_not_found.send(:template)).to eq(:simple_message_text)
    end
  end

  context 'when va_summarize is disabled' do
    it 'renders no solution article card' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::NoSolutionArticles.new(params: payload(intent: 'service_items', nlu_intent: 'keyword'), scope: 'DM')
      response_not_found.call
      expect(response_not_found.send(:template)).to eq(:no_article_found_card)
    end
  end
end
