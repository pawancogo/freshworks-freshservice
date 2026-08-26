# frozen_string_literal: true
module PayloadHelper
  def place_request_payload(display_id:, scope: 'personal', action_id: 'FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_CONTINUE_IN_DM', freddy_feedback: nil)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "developer@435mzr.onmicrosoft.com",
            "external_user_id": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "user_id": "7839866231327250543"
        }
      ],
      "client": {
        "account_id": Account.current.id,
        "channel_id": "7839866231326595475",
        "organisation_id": "460372376810632643"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/submit",
        "scope": scope,
        "action_id": "invoke",
        "payload": {
          "name": "task/submit",
          "type": "invoke",
          "timestamp": "2023-02-14T03:30:28.281Z",
          "localTimestamp": "2023-02-14T03:30:28.281Z",
          "id": "f:179f1592-6d29-36e0-66b8-2f86e7a0f6bb",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1DDD3oaWFZJLLOvYtzbdYRikno3uNfGeVotQknp4MsvampFX49PFdi1vpoDoknyfnm--1_1UlHUyq4t1uotz_rQ",
            "name": "Rehaan Haider",
            "aadObjectId": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "4cb163b7-14fb-4f5b-87ae-24f591fc895d",
            "id": "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy"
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
            "tenant": {
              "id": "4cb163b7-14fb-4f5b-87ae-24f591fc895d"
            },
            "source": {
              "name": "compose"
            }
          },
          "value": {
            "data": {
              "msteams": {
                "type": "task/fetch"
              },
              "display_id": display_id,
              "trace_id": "1234",
              "action_id": action_id,
              "conversation_id": "1234",
              "freddy_feedback": freddy_feedback
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2023-02-14T03:30:28.281Z",
          "rawLocalTimestamp": "2023-02-14T09:00:28.281+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1676345428396,
      "request_id": "ed4c9dc0-ac17-11ed-b6a6-2d72ef6d85fd",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  def place_request_save_payload(display_id:, action_id: 'FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM')
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "developer@435mzr.onmicrosoft.com",
            "external_user_id": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "user_id": "7839866231327250543"
        }
      ],
      "client": {
        "account_id": 940000006,
        "channel_id": "7839866231326595475",
        "organisation_id": "460372376810632643"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "group_id": 123,
        "payload_type": "task/submit",
        "scope": "personal",
        "action_id": "invoke",
        "payload": {
          "name": "task/submit",
          "type": "invoke",
          "timestamp": "2023-02-13T10:15:36.402Z",
          "localTimestamp": "2023-02-13T10:15:36.402Z",
          "id": "f:50c6098d-65f9-887d-7b2e-07653b089ec4",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1DDD3oaWFZJLLOvYtzbdYRikno3uNfGeVotQknp4MsvampFX49PFdi1vpoDoknyfnm--1_1UlHUyq4t1uotz_rQ",
            "name": "Rehaan Haider",
            "aadObjectId": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "4cb163b7-14fb-4f5b-87ae-24f591fc895d",
            "id": "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy"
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
            "tenant": {
              "id": "4cb163b7-14fb-4f5b-87ae-24f591fc895d"
            },
            "source": {
              "name": "compose"
            }
          },
          "value": {
            "data": {
              "msteams": {
                "type": "task/fetch"
              },
              "display_id": display_id,
              "trace_id": "1234",
              "action_id": action_id,
              "requester_email": User.current.email
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2023-02-13T10:15:36.402Z",
          "rawLocalTimestamp": "2023-02-13T15:45:36.402+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1676283336525,
      "request_id": "5ba8fed0-ab87-11ed-ac4d-210657fc1ef7",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  def item_not_found_expected_response
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sorry! This item is not available now.", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{ "columns" => [{ "items" => [{ "actions" => [{ "data" => { "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => { "type" => "task/fetch" } }, "title" => "Close", "type" => "Action.Submit" }], "horizontalAlignment" => "Left", "type" => "ActionSet" }], "type" => "Column", "width" => "auto" }], "type" => "ColumnSet" }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } } } }, type: "continue" }, responseType: "task" } }
  end

  def access_not_present_expected_response
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sorry! This item is not available now.", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{ "columns" => [{ "items" => [{ "actions" => [{ "data" => { "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => { "type" => "task/fetch" } }, "title" => "Close", "type" => "Action.Submit" }], "horizontalAlignment" => "Left", "type" => "ActionSet" }], "type" => "Column", "width" => "auto" }], "type" => "ColumnSet" }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } } } }, type: "continue" }, responseType: "task" } }
  end

  def continue_form_expected_response(item, action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM')
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "70", "items" => [{ "type" => "TextBlock", "text" => "#{item.name}", "size" => "Large", "wrap" => true, "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "#{item.short_description}", "wrap" => true }], "verticalContentAlignment" => "Center" }, { "type" => "Column", "width" => 30, "items" => [{ "type" => "Image", "url" => "https://sample.png", "horizontalAlignment" => "Right", "backgroundImage" => { "verticalAlignment" => "Center" } }] }], "bleed" => true, "horizontalAlignment" => "Center" }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Continue", "data" => { "msteams" => { "type" => "task/fetch" }, "display_id" => item.display_id, "trace_id" => "1234", "conversation_id" => "1234", "action_id" => action_id, "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal" } }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2" } } }, type: "continue" }, responseType: "task" } }
  end

  def place_request_on_portal_response(item)
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => "70", "items" => [{ "type" => "TextBlock", "text" => "#{item.name}", "size" => "Large", "wrap" => true, "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "#{item.short_description}", "wrap" => true }], "verticalContentAlignment" => "Center" }, { "type" => "Column", "width" => 30, "items" => [{ "type" => "Image", "url" => "https://sample.png", "horizontalAlignment" => "Right", "backgroundImage" => { "verticalAlignment" => "Center" } }] }], "bleed" => true, "horizontalAlignment" => "Center" }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.OpenUrl", "title" => "Place Request ↗️", "url" => "https://localhost.freshgenie.com/support/catalog/items/#{item.display_id}?trace_id=1234&advice_type=service_item_suggest" }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2" } } }, type: "continue" }, responseType: "task" } }
  end

  def request_item_form_expected_response(item)
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "#{item.name.truncate(20)}", "wrap" => true, "size" => "extraLarge" }] }, { "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "Requester", "style" => "email", "maxLength" => 256, "id" => "requester_email", "isRequired" => true, "errorMessage" => "This field is required", "value" => "#{User.current.email}" }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Place Request", "data" => { "msteams" => { "type" => "task/fetch" }, "display_id" => "#{item.display_id}", "trace_id" => "1234", "conversation_id" => "1234", "action_id" => "FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM", "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal" } }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2" } } }, type: "continue" }, responseType: "task" } }
  end

  def request_item_form_with_custom_fields_expected_response(item)
    custom_field1 = item.servicebot_fields[0]
    custom_field2 = item.servicebot_fields[1]
    custom_field3 = item.servicebot_fields[2]
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "#{item.name.truncate(20)}", "wrap" => true, "size" => "extraLarge" }] }, { "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "Requester", "style" => "email", "maxLength" => 256, "id" => "requester_email", "isRequired" => true, "errorMessage" => "This field is required", "value" => "#{User.current.email}" }] }, { "type" => "Container", "items" => [{ "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "number", "id" => "#{custom_field1.name}", "isMultiline" => false, "value" => "", "maxLength" => 255, "isRequired" => custom_field1.required, "wrap" => true, "placeholder" => "#{custom_field1.placeholder}", "errorMessage" => "This field is required" }] }, { "type" => "Container", "items" => [{ "type" => "Input.Text", "label" => "#{custom_field2.label}", "id" => "#{custom_field2.name}", "isMultiline" => false, "value" => "", "maxLength" => 255, "isRequired" => custom_field2.required, "wrap" => true, "placeholder" => "#{custom_field2.placeholder}", "errorMessage" => "This field is required" }] }, { "type" => "Container", "items" => [{ "id" => "#{custom_field3.name}", "type" => "Input.Toggle", "label" => "#{custom_field3.label}", "value" => false, "wrap" => true, "isRequired" => custom_field3.required, "errorMessage" => "This field is required" }] }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Place Request", "data" => { "msteams" => { "type" => "task/fetch" }, "display_id" => "#{item.display_id}", "trace_id" => "1234", "conversation_id" => "1234", "action_id" => "FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM", "ext_conversation_id" => "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", "ext_conversation_type" => "personal" } }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2" } } }, type: "continue" }, responseType: "task" } }
  end

  def item_not_saved_expected_response
    { type: "task", view: { task: { value: { title: nil, height: nil, width: nil, card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sorry! Your ticket has not been created. Please try again.", "weight" => "Bolder", "wrap" => true }] }, { "type" => "Container", "items" => [{ "columns" => [{ "items" => [{ "actions" => [{ "data" => { "action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => { "type" => "task/fetch" } }, "title" => "Close", "type" => "Action.Submit" }], "horizontalAlignment" => "Left", "type" => "ActionSet" }], "type" => "Column", "width" => "auto" }], "type" => "ColumnSet" }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } } } }, type: "continue" }, responseType: "task" } }
  end

  def ticket_confirmation_popup_template
    { type: "task", view: { task: { value: { title: nil, height: nil, width: "small", card: { contentType: "application/vnd.microsoft.card.adaptive", content: { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Your ticket has been created.", "weight" => "Bolder", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "msteams" => { "width" => "Full" }, "version" => "1.4" } } }, type: "continue" }, responseType: "task" } }
  end

  def ticket_reference_payload(ticket)
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Here is the ticket for your reference - [[SR-#{ticket.display_id}]](https://localhost.freshgenie.com/support/tickets/#{ticket.display_id})", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "You can go to the servicebot app to see the details", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.OpenUrl", "title" => "Go to app", "url" => "https://teams.microsoft.com/l/chat/0/0?users=28:56624ab3-bf9c-468d-85bc-0abd492e783a" }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", realm_thread_id: "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", group_id: 123, act_as: "bot" }
  end
end
