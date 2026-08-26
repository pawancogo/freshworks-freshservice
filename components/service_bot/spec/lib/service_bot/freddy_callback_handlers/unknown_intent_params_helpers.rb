# frozen_string_literal: true
module UnknownIntentParamsHelpers
  def payload(intent:, nlu_intent:, scope: 'DM', status: nil)
    {
      "query_text": "adobe indesign",
      "query_text_locale": "en",
      "intent_preferences": {
        "solution_articles_enabled": true,
        "service_items_enabled": true,
        "service_items_size": 10
      },
      "channel_product": "ms_teams",
      "channel_context": {
        "user_email": User.current.email,
        "account_id": Account.current.id.to_s,
        "request_id": nil,
        "portal_id": 27000006048,
        "fs_request_id": "6295a1ec-6cde-9dd3-9c42-23c652748dd0",
        "group_id": "1234",
        "user_id": 8,
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true,
        },
        "channel_params": {
          "client": {
            "accountId": Account.current.id.to_s,
            "channelUniqueId": "b52a01b6-f1ac-4849-9b41-7883e8081047",
            "applicationId": "3",
            "channelId": "7839866231326590796"
          },
          "appUser": {
            "role": 2,
            "externalUserId": "6456360425812339590",
            "profile": {
              "profileUniqueId": User.current.email
            }
          },
          "channelType": "MS_TEAMS",
          "event": "MESSAGE_RECEIVED",
        },
        scope: scope,
        "channel_type": "MS_TEAMS",
      },

      "responses": [
        {
          "message_text": 'Hi',
          "intent_type": intent,
          intent_meta: {
            status: status
          },
          "keyword_query": "adobe indesign",
          "nlu_intent": nlu_intent,
          "trace_id": "c264cafa-17f7-460b-9edc-1a3f5435ea0b"
        }
      ]
    }.with_indifferent_access
  end

  def feedback_response
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "version" => "1.2", "msteams" => { "width" => "Full" }, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "type" => "Container", "spacing" => "Default", "items" => [{ "type" => "TextBlock", "wrap" => true, "text" => "Hi", "weight" => "Default", "spacing" => "Medium" }, { "type" => "ActionSet", "actions" => [] }], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom" } ] } } }, realm: "ms_teams", user_email: "sample@freshservice.com", act_as: "bot" }
  end

  def non_feedback_response
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "version" => "1.2", "msteams" => {"width" => "Full"}, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{"type" => "Container", "spacing" => "Default", "items" => [{"type" => "TextBlock", "wrap" => true, "text" => I18n.t('answer_bot.templates.raise_a_ticket_message'), "weight" => "Default", "spacing" => "Medium"}, {"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Raise a ticket", "data" => {"msteams" => {"type" => "task/fetch"}, "trace_id" => nil, "description" => "adobe indesign", "conversation_id" => nil, "ask_feedback" => nil, "channel_unique_id" => nil, "is_helpful" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM"}}]}], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom"}]}}}, realm: "ms_teams", user_email: @agent.email, act_as: "bot"}
  end

  def raise_ticket_response_si
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "version" => "1.2", "msteams" => {"width" => "Full"}, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{"type" => "Container", "spacing" => "Default", "items" => [{"type" => "TextBlock", "wrap" => true, "text" => "I haven't found any relevant service items from my library. Could you please raise a ticket to move forward", "weight" => "Default", "spacing" => "Medium"}, {"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Raise a ticket", "data" => {"msteams" => {"type" => "task/fetch"}, "trace_id" => nil, "description" => "adobe indesign", "conversation_id" => nil, "channel_unique_id" => nil, "ask_feedback" => nil, "is_helpful" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM"}}]}], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom"}]}}}, realm: "ms_teams", user_email: @agent.email, act_as: "bot"}
  end

  def raise_ticket_response
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "version" => "1.2", "msteams" => {"width" => "Full"}, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{"type" => "Container", "spacing" => "Default", "items" => [{"type" => "TextBlock", "wrap" => true, "text" => I18n.t('answer_bot.templates.raise_a_ticket_message'), "weight" => "Default", "spacing" => "Medium"}, {"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Raise a ticket", "data" => {"msteams" => {"type" => "task/fetch"}, "trace_id" => nil, "description" => "adobe indesign", "conversation_id" => nil, "channel_unique_id" => nil, "ask_feedback" => nil, "is_helpful" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM"}}]}], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom"}]}}}, realm: "ms_teams", user_email: @agent.email, act_as: "bot"}
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def stub_channel_id
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
  end

  def enable_chatgpt
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
  end
end
