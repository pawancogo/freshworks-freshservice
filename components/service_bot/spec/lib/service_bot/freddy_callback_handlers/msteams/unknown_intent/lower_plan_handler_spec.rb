# frozen_string_literal: true

require 'spec_helper'
require_relative '../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::LowerPlanHandler do
  include UnknownIntentParamsHelpers

  before do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  def dm_error_response
    { channelId: 1234, channelType: "MS_TEAMS", to: User.current.email, message: { content: { type: "TEXT", text: "I'm sorry, I didn't understand your command. Please use the **help** command to understand what all commands I can help you with." } } }
  end

  def group_error_response
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "I'm sorry, I didn't understand your command. Please use the **help** command to understand what all commands I can help you with.", "weight" => "Lighter", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", realm_thread_id: nil, group_id: "1234", act_as: "bot" }
  end

  context 'when scope is DM' do
    it 'sends error message to DM' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::LowerPlanHandler.new(params: payload(intent: 'unknown', nlu_intent: 'unknown'))
      expect(response_not_found.send(:dm_payload)).to eq(dm_error_response)
      response_not_found.call
    end
  end

  context 'when scope is Group' do
    it 'sends error message to Channel' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::LowerPlanHandler.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', scope: 'GROUP'))
      expect(response_not_found.send(:group_payload)).to eq(group_error_response)
      response_not_found.call
    end
  end
end
