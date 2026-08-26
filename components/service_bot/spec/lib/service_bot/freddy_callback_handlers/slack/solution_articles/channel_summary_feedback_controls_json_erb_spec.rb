# frozen_string_literal: true
require 'spec_helper'
describe 'channel_summary_feedback_controls.json.erb' do

  def expected_response
    {
      "blocks": [
        {
          "type": "section",
          "text": {
            "type": "mrkdwn",
            "text": "*Let me know if this helped. Otherwise, please provide more context or explore other options.*"
          }
        },
        {
          "type": "actions",
          "elements": [
            {
              "type": "button",
              "text": {
                "type": "plain_text",
                "emoji": true,
                "text": "Search service items"
              },
              "value": "{\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\",\"freddy_ui_action\":\"search_service_item\",\"event_type\":\"app_mention\",\"markdown_text\":null}",
              "action_id": "FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_GROUP"
            },
            {
              "type": "button",
              "text": {
                "type": "plain_text",
                "text": "Search on portal ↗️",
                "emoji": true
              },
              "url": "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b"
            },
            {
              "type": "button",
              "text": {
                "type": "plain_text",
                "emoji": true,
                "text": "Raise a Ticket"
              },
              "value": "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"ask_feedback\":false,\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\",\"ext_channel_id\":null,\"channel_unique_id\":null}",
              "action_id": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP"
            }
          ]
        }
      ]
    }.with_indifferent_access
  end

  def expected_response_with_feedback_buttons
    {
      "blocks": [
        {
          "type": "actions",
          "elements": [
            {
              "type": "button",
              "text": {
                "type": "plain_text",
                "emoji": true,
                "text": ":thumbsup:"
              },
              "value": "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES\",\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\",\"ext_channel_id\":null,\"channel_unique_id\":null,\"data\":null,\"context\":null}",
              "action_id": "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES"
            },
            {
              "type": "button",
              "text": {
                "type": "plain_text",
                "emoji": true,
                "text": ":thumbsdown:"
              },
              "value": "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO\",\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\",\"ext_channel_id\":null,\"channel_unique_id\":null,\"data\":null,\"context\":null}",
              "action_id": "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO"
            }
          ]
        }
      ]
    }.with_indifferent_access
  end

  context 'when conversational_support_in_slack_channel is not enabled' do
    it 'posts feedback controls payload to group scope' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
      template_params = { trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", search_on_portal_url: "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "GROUP", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", raise_ticket: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: true, search_service_items: true, ask_feedback: false }, excluded_article_ids: [276, 277] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_summary_feedback_controls)).to eq(expected_response)
    end
  end

  context 'when conversational_support_in_slack_channel is enabled' do
    it 'posts feedback controls payload to group scope' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      template_params = { trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "GROUP", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: false, search_service_items: false, ask_feedback: false, show_thumbs_up: true, show_thumbs_down: true, hide_raise_a_ticket: true }, excluded_article_ids: [276, 277] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_summary_feedback_controls)).to eq(expected_response_with_feedback_buttons)
    end
  end

  context 'when multiturn_support_in_slack_channel is enabled' do
    it 'posts feedback controls payload to group scope' do
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
      template_params = { trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "GROUP", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: false, search_service_items: false, ask_feedback: false, show_thumbs_up: true, show_thumbs_down: true, hide_raise_a_ticket: true }, excluded_article_ids: [276, 277] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :channel_summary_feedback_controls)).to eq(expected_response_with_feedback_buttons)
    end
  end
end
