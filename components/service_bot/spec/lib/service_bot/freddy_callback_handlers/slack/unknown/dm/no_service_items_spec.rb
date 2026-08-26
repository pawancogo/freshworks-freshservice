# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../dm_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems do
  include DmParamsHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
  end

  context 'when intent type is unknown' do
    it 'nlu_intent is service_items for level 1' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems.new(params: dm_params({intent_type: 'unknown', nlu_intent: 'service_items'}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_one_output_payload(feedback_property: 'catalog_items'))
    end

    it 'nlu_intent is service_items for level 2' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems.new(params: dm_params({intent_type: 'unknown', nlu_intent: 'service_items', solution_articles_enabled: false}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_two_output_payload(feedback_property: 'catalog_items'))
    end
  end

  context 'when intent type is service_items' do
    it 'after acl no service items are left' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems.new(params: dm_params({intent_type: 'service_items'}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_one_output_payload(feedback_property: 'catalog_items'))
    end
  end

  context 'when chat gpt is enabled' do
    it 'calls default handler' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems.new(params: dm_params({intent_type: 'unknown', nlu_intent: 'service_items', solution_articles_enabled: false}))
      allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload)[:body]['SLACK']['text']).to eq("I haven't found any relevant service items from my library. Could you please raise a ticket to move forward")
      expect(response_not_found).to have_received(:conv_summary_from_freddy).once
      expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: dm_params({intent_type: 'unknown', nlu_intent: 'service_items', solution_articles_enabled: false})).once
    end
  end

  context 'when streaming flag is enabled' do
    it 'calls post_or_update_message' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems).to receive(:post_or_update_message).and_return('streaming success')
      # Mock conv_summary_from_freddy to avoid external calls
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems).to receive(:conv_summary_from_freddy)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems.new(params: dm_params({intent_type: 'service_items'}).with_indifferent_access)
      expect(response_not_found.call).to eq('streaming success')
    end
  end
end
