# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../dm_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults do
  include DmParamsHelper

  context 'when intent type is hybrid' do
    it 'calls no hybrid results handler and only search on portal flag is true' do
      @agent.make_current
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults.new(params: dm_params({intent_type: 'hybrid'}))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(response_not_found_level_two_output_payload)
    end
  end

  context 'when streaming flag is enabled' do
    it 'calls post_or_update_message' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults).to receive(:post_or_update_message).and_return('streaming success')
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults.new(params: dm_params({intent_type: 'hybrid'}))
      expect(response_not_found.call).to eq('streaming success')
    end
  end
end
