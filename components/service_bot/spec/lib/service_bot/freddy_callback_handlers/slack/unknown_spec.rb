# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent do
  def unknown_intent_params(scope: 'GROUP')
    # rubocop:disable Style/StringLiterals, Layout/SpaceAroundOperators, Layout/SpaceAfterComma, Style/WordArray
    {"product":"freshservice","advice_callback_url":"https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent","account_id":"1","group_id":"797","query_text":"asljdflasjdfljsaldfjaslkdfjsalfjsdkjk","query_text_locale":"en","intent_preferences":{"smalltalk_enabled":false,"solution_articles_enabled":true,"solution_articles_include_private":true,"solution_articles_size":10,"service_items_enabled":true,"service_items_include_private":true,"service_items_size":10,"static_actions_enabled":false,"static_action_classes":["fservice_agent_actions","fservice_requester_actions"],"canned_responses_enabled":false,"canned_responses_size":3,"include_solution_article_description":true,"include_service_item_description":true},"conversation_id":"dda3ff03-71d7-422e-9972-133e197302cf","message_id":"1629201990.000500","channel_type":"chat","channel_product":"slack","channel_context":{"user_email":"sample@freshservice.com","channel_id":7839866231326566167,"channel_type":"SLACK","account_id":610000854,"request_id":"39f5f814-68e6-419f-954e-91af3882e359","portal_id":797,"recieved_at":1629201991275,"fs_request_id":"6412fef6-c0cd-9612-a88b-5cb82ac5787f","user_id":9968,"event_type":"app_mention","channel_message_id":"1629201990.000500","channel_thread_id": nil,"group_id":7839866231326582371,"scope":scope},"responses":[{"message_id":"f16efee2-e247-4c41-8ae9-5d80defd603d","trace_id":"a9159936-32cb-4531-b236-9a82f31e7c10","intent_type":"unknown","intent_meta":{}}],"id":"slack"}.with_indifferent_access
    # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Layout/SpaceAfterComma, Style/WordArray
  end

  it 'calls Group handler when scope is GROUP' do
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group).to receive(:call).and_return('success')
    @agent.make_current
    cant_find_anything = ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent.new(params: unknown_intent_params)
    expect(cant_find_anything.call).to eq 'success'
  end

  it 'calls Dm handler when scope is DM' do
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm).to receive(:call).and_return('success')
    @agent.make_current
    cant_find_anything = ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent.new(params: unknown_intent_params(scope: 'DM'))
    expect(cant_find_anything.call).to eq 'success'
  end
end
