# frozen_string_literal: true
module DmParamsHelper
  def dm_params(options)
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: Account.current.id,
      group_id: '1000001738',
      query_text: 'test',
      query_text_locale: 'en',
      intent_preferences: {
        smalltalk_enabled: true,
        nlu_enabled: true,
        solution_articles_enabled: true,
        solution_articles_include_private: true,
        solution_articles_size: 10,
        service_items_enabled: true,
        service_items_include_private: true,
        service_items_size: 10,
        static_actions_enabled: true,
        canned_responses_enabled: false,
        canned_responses_size: nil,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        channel_unique_id: 'ABCD1234',
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'SLACK',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: 'DM',
        group_id: '1000001738',
        intent_preferences: {
          solution_articles_enabled: options.key?(:solution_articles_enabled) ? options[:solution_articles_enabled] : true,
          service_items_enabled:  options.key?(:service_items_enabled) ? options[:solution_articles_enabled] : true,
        }
      },
      responses: [
        {
          message_id: '88fdeced-a6ef-4e5d-8b9f-0d058aa1bef1',
          trace_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
          intent_type: options[:intent_type],
          message_text: 'I understand.',
          nlu_intent: options[:nlu_intent] || 'keyword',
          intent_meta: { status: options[:status] }
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def response_not_found_level_one_output_payload(intent: 'service_items', feedback_property: nil)
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: I18n.t('answer_bot.templates.no_relevant_results_found_message'),
          blocks: [
            message_block,
            {
              type: "actions",
              elements: [
                intent.eql?('service_items') ? search_solution_articles : search_service_items,
                search_on_portal(feedback_property: feedback_property),
                raise_a_ticket
              ]
            }
          ]
        }
      },
      realm: "slack",
      realm_thread_id: nil,
      realm_workspace_id: 'ABCD1234',
      reference_id: nil,
      user_email: @agent.email
    }.with_indifferent_access
  end

  def response_not_found_level_two_output_payload(feedback_property: nil)
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: I18n.t('answer_bot.templates.no_relevant_results_found_message'),
          blocks: [
            message_block,
            {
              type: "actions",
              elements: [
                search_on_portal(feedback_property: feedback_property),
                raise_a_ticket
              ]
            }
          ]
        }
      },
      realm: "slack",
      realm_thread_id: nil,
      realm_workspace_id: 'ABCD1234',
      reference_id: nil,
      user_email: @agent.email
    }.with_indifferent_access
  end

  def message_block
    {
      type: "section",
      text: {
        type: "mrkdwn",
        text: I18n.t('answer_bot.templates.no_relevant_results_found_message')
      }
    }
  end

  def search_solution_articles
    {
      type: "button",
      text: {
        type: "plain_text",
        emoji: true,
        text: "Search solution articles"
      },
      value: "{\"group_id\":\"1000001738\",\"parent_thread_id\":null,\"trace_id\":\"24851e3d-c6a0-443d-a0c6-5a8939d4befa\",\"query_text\":\"test\",\"is_helpful\":false,\"conversation_id\":\"a14cda08-37e5-488b-8617-ff890519a727\",\"freddy_ui_action\":\"search_solution_article\",\"event_type\":\"message_received\",\"markdown_text\":null}",
      action_id: "FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM"
    }
  end

  def search_service_items
    {
      type: "button",
      text: {
        type: "plain_text",
        emoji: true,
        text: "Search service items"
      },
      value: "{\"group_id\":\"1000001738\",\"parent_thread_id\":null,\"trace_id\":\"24851e3d-c6a0-443d-a0c6-5a8939d4befa\",\"query_text\":\"test\",\"is_helpful\":false,\"conversation_id\":\"a14cda08-37e5-488b-8617-ff890519a727\",\"freddy_ui_action\":\"search_service_item\",\"event_type\":\"message_received\",\"markdown_text\":null}",
      action_id: "FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM"
    }
  end

  def search_on_portal(feedback_property: nil)
    {
      type: "button",
      text: {
        type: "plain_text",
        text: "Search on portal ↗️",
        emoji: true
      },
      url: feedback_property ? "https://localhost.freshgenie.com/support/search?conversation_id=a14cda08-37e5-488b-8617-ff890519a727&feedback_property=#{feedback_property}&term=test&trace_id=24851e3d-c6a0-443d-a0c6-5a8939d4befa" : 'https://localhost.freshgenie.com/support/search?conversation_id=a14cda08-37e5-488b-8617-ff890519a727&term=test&trace_id=24851e3d-c6a0-443d-a0c6-5a8939d4befa'
    }
  end

  def raise_a_ticket
    {
      type: "button",
      text: {
        type: "plain_text",
        emoji: true,
        text: "Raise a Ticket"
      },
      value: "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM\",\"group_id\":\"1000001738\",\"parent_thread_id\":null,\"trace_id\":\"24851e3d-c6a0-443d-a0c6-5a8939d4befa\",\"query_text\":\"test\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"a14cda08-37e5-488b-8617-ff890519a727\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}",
      action_id: "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM"
    }
  end

  def conversational_support_response_not_found
    { "is_markdown" => false, "body" => { "SLACK" => { "text" => I18n.t('answer_bot.templates.raise_a_ticket_message'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t('answer_bot.templates.raise_a_ticket_message') } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM\",\"group_id\":\"1000001738\",\"parent_thread_id\":null,\"trace_id\":\"24851e3d-c6a0-443d-a0c6-5a8939d4befa\",\"query_text\":\"test\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"a14cda08-37e5-488b-8617-ff890519a727\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM" }] }] } }, "realm" => "slack", "realm_thread_id" => nil, "realm_workspace_id" => 'ABCD1234', "reference_id" => nil , "user_email" => User.current.email }
  end

  def follow_up_response
    { is_markdown: false, body: {"SLACK" => {"blocks" => [{"text" => {"text" => "I understand.", "type" => "mrkdwn"}, "type" => "section"}], "text" => "I understand."}}, realm: "slack",  realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, user_email: @agent.email }
  end

  def feedback_with_button
    { is_markdown: false, body: { 'SLACK' => { 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => '*Let me know if this helped. Otherwise, please provide more context or explore other options.*' } }, { 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsup:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES","group_id":"1000001738","parent_thread_id":null,"trace_id":"24851e3d-c6a0-443d-a0c6-5a8939d4befa","query_text":"test","conversation_id":"a14cda08-37e5-488b-8617-ff890519a727","ext_channel_id":null,"channel_unique_id":"ABCD1234"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':thumbsdown:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO","group_id":"1000001738","parent_thread_id":null,"trace_id":"24851e3d-c6a0-443d-a0c6-5a8939d4befa","query_text":"test","conversation_id":"a14cda08-37e5-488b-8617-ff890519a727","ext_channel_id":null,"channel_unique_id":"ABCD1234"}', 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' }, { 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => ':admission_tickets:' }, 'value' => '{"action_id":"FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_DM","group_id":"1000001738","parent_thread_id":null,"trace_id":"24851e3d-c6a0-443d-a0c6-5a8939d4befa","query_text":"test","is_helpful":false,"ask_feedback":null,"conversation_id":"a14cda08-37e5-488b-8617-ff890519a727","ext_channel_id":null,"channel_unique_id":"ABCD1234"}', 'action_id' => 'FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_DM' }] }] } }, realm: 'slack', user_email: 'sample@freshservice.com', realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil }
  end
end
