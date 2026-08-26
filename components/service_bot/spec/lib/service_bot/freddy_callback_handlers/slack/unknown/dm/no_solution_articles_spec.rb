# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../dm_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles do
  include DmParamsHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  context 'when intent type is unknown' do
    it 'nlu_intent is solution_articles for level 1' do
      stub_freshchannel_api_call
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles.new(params: dm_params({intent_type: 'unknown', nlu_intent: 'solution_articles'}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_one_output_payload(intent: 'solution_articles', feedback_property: 'solutions'))
    end

    it 'nlu_intent is solution_articles for level 2' do
      stub_freshchannel_api_call
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles.new(params: dm_params({intent_type: 'unknown', nlu_intent: 'solution_articles', service_items_enabled: false}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_two_output_payload(feedback_property: 'solutions'))
    end
  end

  context 'when intent type is solution_articles' do
    it 'after acl no service items are left' do
      stub_freshchannel_api_call
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles.new(params: dm_params({intent_type: 'solution_articles'}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_one_output_payload(intent: 'solution_articles', feedback_property: 'solutions'))
    end
  end

  context 'when chatgpt is enabled and conversational_support_in_slack_channel? is true' do
    it 'post raise ticket button in DM' do
      stub_freshchannel_api_call
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles.new(params: dm_params(intent_type: 'solution_articles'))
      allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
      response_not_found.call
      expect(response_not_found).to have_received(:conv_summary_from_freddy).once
      expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: dm_params(intent_type: 'solution_articles')).once
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(conversational_support_response_not_found)
    end
  end

  context 'when testing message variations based on chatgpt and agent handover flags' do
    let(:params) { dm_params(intent_type: 'solution_articles') }
    let(:handler) { described_class.new(params: params) }

    before do
      stub_freshchannel_api_call
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
    end

    it 'returns raise_ticket_or_live_agent when chatgpt is enabled and agent handover is true' do
      allow(handler).to receive(:chatgpt_enabled?).and_return(true)
      allow(Account.current).to receive(:mee_agent_live_handover?).and_return(true)
      expect(I18n).to receive(:t).with('answer_bot.templates.raise_ticket_or_live_agent')
      handler.send(:message)
    end

    it 'returns raise_a_ticket_message when chatgpt is enabled but agent handover is false' do
      allow(handler).to receive(:chatgpt_enabled?).and_return(true)
      allow(Account.current).to receive(:mee_agent_live_handover?).and_return(false)
      expect(I18n).to receive(:t).with('answer_bot.templates.raise_a_ticket_message')
      handler.send(:message)
    end

    it 'returns no_relevant_results_found_message when chatgpt is disabled' do
      allow(handler).to receive(:chatgpt_enabled?).and_return(false)
      expect(I18n).to receive(:t).with('answer_bot.templates.no_relevant_results_found_message')
      handler.send(:message)
    end
  end

  context 'when streaming flag is enabled' do
    it 'calls post_or_update_message' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles).to receive(:post_or_update_message).and_return('streaming success')
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles.new(params: dm_params(intent_type: 'solution_articles'))
      expect(response_not_found.call).to eq('streaming success')
    end
  end

  def stub_freshchannel_api_call
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
  end
end
