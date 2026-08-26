# frozen_string_literal: true
module UpdateTicketHelper
  def payload(options = {})
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "sample@5rtlmc.onmicrosoft.com",
            "external_user_id": "ac589211-71be-4633-b5b8dd938d057"
          },
          "user_id": "78398662313272760"
        }
      ],
      "client": {
        "account_id": 1,
        "channel_id": "7839866231326600314",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": "group",
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2023-03-02T10:12:55.828Z",
          "localTimestamp": "2023-03-02T10:12:55.828Z",
          "id": "f:9d2440ea-ade1-5239-c469-4eff1040329d",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1fBMtfded1BEQOhPid_Il7qS-qWC4boSzdDWJwn7ABzdWfx1ekZVoMGzjbk9l3twYfy7gUoV88lM-wGsFM_DOFA",
            "name": "Sample Test",
            "aadObjectId": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "conversation": {
            "isGroup": true,
            "conversationType": "channel",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2;messageid=1677751788707"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "channel": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "team": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "tenant": {
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "compose"
            },
            "legacy": {
              "replyToId": "1:1eUKJaLBZksbQhL0rk756sUm11LNn_AMj_btJnfNOdjE"
            }
          },
          "replyToId": "1677751788707",
          "value": {
            "data": {
              "trace_id": 123,
              "ask_feedback": false,
              "account_id": 1,
              "is_helpful": false,
              "action_id": "FS_SERVICE_BOT_MSTEAMS_ASSIGN_AGENT_GROUP",
              "selected_agent": options[:selected_agent],
              "type": "task/fetch",
              "group_id": 7839866231667422,
              "ticket_id": options[:ticket_id],
              "realm_thread_id": 16787822403,
              "set_default_locale": options[:set_locale]
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2023-03-02T10:12:55.828Z",
          "rawLocalTimestamp": "2023-03-02T15:42:55.828+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 16777519861,
      "request_id": "cd7a56e0-b8e2-11ed-bac2-a9a9ec0ddd8f",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  def error_view
    { type: "task", view: { task: { value: { title: nil, height: nil, width: "small", card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Failed to assign agent", "weight" => "Bolder", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "msteams" => {"width" => "Full"}, "version" => "1.4" } } }, type: "continue" }, responseType: "task" } }
  end

  def no_agent_group_view
    { type: "task", view: { task: { value: { title: nil, height: nil, width: "small", card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "No agent assigned to this group", "weight" => "Bolder", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json",  "msteams" => {"width" => "Full"}, "version" => "1.4"  } } }, type: "continue" }, responseType: "task" } }
  end

  def update_payload(options = {})
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "sample@5rtlmc.onmicrosoft.com",
            "external_user_id": "ac589211-71be-4633-b5b8dd938d057"
          },
          "user_id": "78398662313272760"
        }
      ],
      "client": {
        "account_id": 1,
        "channel_id": "7839866231326600314",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": "group",
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2023-03-02T10:12:55.828Z",
          "localTimestamp": "2023-03-02T10:12:55.828Z",
          "id": "f:9d2440ea-ade1-5239-c469-4eff1040329d",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1fBMtfded1BEQOhPid_Il7qS-qWC4boSzdDWJwn7ABzdWfx1ekZVoMGzjbk9l3twYfy7gUoV88lM-wGsFM_DOFA",
            "name": "Sample Test",
            "aadObjectId": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "conversation": {
            "isGroup": true,
            "conversationType": "channel",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2;messageid=1677751788707"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "channel": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "team": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "tenant": {
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "compose"
            },
            "legacy": {
              "replyToId": "1:1eUKJaLBZksbQhL0rk756sUm11LNn_AMj_btJnfNOdjE"
            }
          },
          "replyToId": "1677751788707",
          "value": {
            "data": {
              "trace_id": 123,
              "ask_feedback": false,
              "account_id": 1,
              "is_helpful": false,
              "action_id": "FS_SERVICE_BOT_MSTEAMS_ASSIGN_AGENT_GROUP",
              "selected_agent": options[:selected_agent],
              "type": "task/fetch",
              "group_id": 7839866231667422,
              "ticket_id": options[:ticket_id],
              "realm_thread_id": 16787822403,
              "set_default_locale": options[:set_locale]
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2023-03-02T10:12:55.828Z",
          "rawLocalTimestamp": "2023-03-02T15:42:55.828+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 16777519861,
      "request_id": "cd7a56e0-b8e2-11ed-bac2-a9a9ec0ddd8f",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  def expected_payload(options = {})
    {
      "type": "task",
      "view": {
        "task": {
          "value": {
            "title": nil,
            "height": nil,
            "width": nil,
            "card": {
              "contentType": "application/vnd.microsoft.card.adaptive",
              "content": {
                "type": "AdaptiveCard",
                "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
                "version": "1.2",
                "body": [
                  {
                    "type": "Input.ChoiceSet",
                    "id": "selected_agent",
                    "label": "Assign Agent",
                    "isRequired": true,
                    "errorMessage": "This field is required",
                    "placeholder": "Select agent",
                    "value": nil,
                    "choices": [
                      {
                        "title": @agent.name,
                        "value": @agent.email
                      }
                    ]
                  }
                ],
                "actions": [
                  {
                    "type": "Action.Submit",
                    "title": "Update",
                    "data": {
                      "msteams": {
                        "type": "task/fetch"
                      },
                      "action_id": "FS_SERVICE_BOT_MSTEAMS_UPDATE_TICKET_IN_GROUP",
                      "ticket_id": options[:ticket_id],
                      "set_default_locale": nil,
                    }
                  }
                ]
              }
            }
          },
          "type": "continue"
        },
        "responseType": "task"
      }
    }
  end
end
