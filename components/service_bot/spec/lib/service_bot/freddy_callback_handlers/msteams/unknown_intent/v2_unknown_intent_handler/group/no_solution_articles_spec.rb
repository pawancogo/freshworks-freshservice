# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoSolutionArticles do
  include UnknownIntentParamsHelpers

  before do
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  context 'when conversational_support_in_msteams_channel is disabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
    end
    context 'when intent type is unknown' do
      it 'nlu_intent is solution_articles in group scope' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoSolutionArticles.new(params: payload(intent: 'unknown', nlu_intent: 'solution_articles', scope: 'GROUP'), scope: 'GROUP')
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        response_not_found.call
        unknown_intent_values = response_not_found.send(:values)
        expect(unknown_intent_values.keys).to eq(%i(feedback_meta feedback_controls message))
        expect(unknown_intent_values.dig(:message)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
      end
    end

    context 'when intent type is solution articles' do
      it 'after acl no articles are left in group scope' do
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoSolutionArticles.new(params: payload(intent: 'solution_articles', nlu_intent: 'keyword', scope: 'GROUP'), scope: 'GROUP')
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        response_not_found.call
        unknown_intent_values = response_not_found.send(:values)
        expect(unknown_intent_values.keys).to eq(%i(feedback_meta feedback_controls message))
        expect(unknown_intent_values.dig(:message)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
      end
    end
  end

  context 'when conversational_support_in_msteams_channel is enabled' do
    it 'returns template with raise a ticket button' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      @agent.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::NoSolutionArticles.new(params: payload(intent: 'service_items', nlu_intent: 'keyword'), scope: 'GROUP')
      allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
      response_not_found.call
      expect(response_not_found).to have_received(:conv_summary_from_freddy).once
      expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: payload(intent: 'service_items', nlu_intent: 'keyword')).once
      expect(response_not_found.send(:results_not_found_channel_payload)).to eq({ is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'spacing' => 'Default', 'items' => [{ 'type' => 'TextBlock', 'wrap' => true, 'text' => I18n.t('answer_bot.templates.raise_a_ticket_message'), 'weight' => 'Default', 'spacing' => 'Medium' }, { 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => 'Raise a ticket', 'data' => { 'msteams' => { 'type' => 'task/fetch' }, 'trace_id' => nil, 'description' => 'adobe indesign', 'conversation_id' => nil, 'ask_feedback' => nil, 'channel_unique_id' => nil, 'is_helpful' => nil, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_GROUP' }}]}], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }]}}}, realm: 'ms_teams', realm_thread_id: nil, group_id: '1234', act_as: 'bot' })
    end
  end
end
