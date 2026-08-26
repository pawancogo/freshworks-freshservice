# frozen_string_literal: true
require 'spec_helper'
describe 'kbase_articles_summary.json.erb' do
  def expected_response_with_summary
    {
      "blocks": [
        {
          "type": "section",
          "text": {
            "type": "mrkdwn",
            "text": "this is sample summary"
          }
        },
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
              "action_id": "FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM"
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
              "value": "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM\",\"group_id\":1234,\"parent_thread_id\":\"1619234382.000400\",\"trace_id\":\"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"ask_feedback\":false,\"conversation_id\":\"391ac4a0-12ba-4e82-b455-c33948484bfd\",\"ext_channel_id\":null,\"channel_unique_id\":null}",
              "action_id": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM"
            }
          ]
        }
      ]
    }.with_indifferent_access
  end

  def expected_response_with_summary_group_scope
    {
      "blocks": [
        {
          "type": "section",
          "text": {
            "type": "mrkdwn",
            "text": "this is sample summary"
          }
        }
      ]
    }.with_indifferent_access
  end

  def summarization_response_with_context_switch_message
    { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "@sample, continuing the conversation from channel about this: printer issues" } }, { "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "this is sample summary" } }] }
  end

  context 'when summarized content is present and scope is DM' do
    it 'renders summary template with summary' do
      template_params = { summarized_content: "this is sample summary", public: false, trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", search_on_portal_url: "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "DM", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", raise_ticket: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_DM", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: true, search_service_items: true, ask_feedback: false }, excluded_article_ids: [238, 239] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :kbase_articles_summary)).to eq(expected_response_with_summary)
    end
  end

  context 'when summarized content is present and scope is GROUP' do
    it 'renders summary template with summary without feedback controls' do
      template_params = { summarized_content: "this is sample summary", public: true, trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", search_on_portal_url: "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "GROUP", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", raise_ticket: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: true, search_service_items: true, ask_feedback: false }, excluded_article_ids: [227, 228] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :kbase_articles_summary)).to eq(expected_response_with_summary_group_scope)
    end
  end

  context 'when summarized content is present, scope is DM and context switch msg is present' do
    it 'renders summary template with summary with context switch msg' do
      template_params = { context_switch_message: "@sample, continuing the conversation from channel about this: printer issues", summarized_content: "this is sample summary", public: true, trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", search_on_portal_url: "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "GROUP", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", raise_ticket: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: true, search_service_items: true, ask_feedback: false }, excluded_article_ids: [227, 228] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :kbase_articles_summary)).to eq(summarization_response_with_context_switch_message)
    end
  end

  context 'when external citations are present' do
    it 'renders summary template with external citations' do
      template_params = { citations: true, external_articles: [{ "id_at_source": "39e102d3bd870cafee36c74295216712", "document_uri": "https://5rtlmc.sharepoint.com/sites/wifisiterehaan/SitePages/Wifi.aspx", "source_type": "external", "title_text": "hello" }], summarized_content: "this is sample summary", public: true, trace_id: "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", search_on_portal_url: "https://localhost.freshgenie.com/support/search?conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd&feedback_property=solutions&term=printer+issues&trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", parent_thread_id: "1619234382.000400", group_id: 1234, query_text: "printer issues", scope: "GROUP", conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", raise_ticket: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP", action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP", event_type: "app_mention", markdown_text: nil, feedback_controls: { more_solution_articles: false, search_on_portal: true, search_service_items: true, ask_feedback: false }, excluded_article_ids: [227, 228] }
      expected_response = { "blocks" => [{ "text" => { "text" => "this is sample summary", "type" => "mrkdwn" }, "type" => "section" }, { "type" => "divider" }, { "text" => { "text" => "*View Sources*", "type" => "mrkdwn" }, "type" => "section" }, { "text" => { "text" => ":book: <https://5rtlmc.sharepoint.com/sites/wifisiterehaan/SitePages/Wifi.aspx |*hello*>", "type" => "mrkdwn" }, "type" => "section" }] }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :kbase_articles_summary)).to eq(expected_response)
    end
  end
end
