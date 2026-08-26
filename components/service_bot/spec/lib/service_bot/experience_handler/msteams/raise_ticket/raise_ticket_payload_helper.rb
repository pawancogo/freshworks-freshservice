# frozen_string_literal: true
module RaiseTicketPayloadHelper
  def payload(options = {})
    {
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": options[:scope],
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2022-09-15T13:53:53.587Z",
          "localTimestamp": "2022-09-15T13:53:53.587Z",
          "id": "f:f4919429-8ef4-0206-f9f6-003a623e0d56",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1DDD3oaWFZJLLOvYtzbdYRikno3uNfGeVotQknp4MsvampFX49PFdi1vpoDoknyfnm--1_1UlHUyq4t1uotz_rQ",
            "name": "User",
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
            },
            "legacy": {
              "replyToId": "1:1vbotxVeEixU1XsCsBUiNADD2NGC3Y3imBGNZAY1U4no"
            }
          },
          "replyToId": "1663249505178",
          "value": {
            "data": {
              "action_id": options[:action_id] || "FS_SERVICE_BOT_OPEN_CONVERSATION_FORM_IN_DM",
              "ticket_id": options[:ticket_id],
              "note_text": options[:note_text],
              "is_private_note": options[:is_private_note],
              "type": "task/fetch",
              "trace_id": "abc1234",
              "is_helpful": false,
              "description": 'raise',
              "conversation_id": 'b075179c-c9cb-4e24-9c9a-3ef432279aa9',
              "ask_feedback": options[:ask_feedback],
              "workspace_id": options[:workspace_id]
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2022-09-15T13:53:53.587Z",
          "rawLocalTimestamp": "2022-09-15T19:23:53.587+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "channel_type": "MS_TEAMS"
    }.with_indifferent_access
  end

  def ticket_create_message
    {type: "task", view: {task: {value: {title: nil, height: nil, width: "small", card: {contentType: "application/vnd.microsoft.card.adaptive", content: {"type" => "AdaptiveCard", "body" => [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "Your ticket has been created.", "weight" => "Bolder", "wrap" => true}]}], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "msteams" => {"width" => "Full"}, "version" => "1.4"}}}, type: "continue"}, responseType: "task"}}
  end

  def ticket_creation_failed
    {type: "task", view: {task: {value: {title: nil, height: nil, width: nil, card: {contentType: "application/vnd.microsoft.card.adaptive", content: {"type" => "AdaptiveCard", "body" => [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "Sorry! Your ticket has not been created. Please try again.", "weight" => "Bolder", "wrap" => true}]}, { "type" => "Container", "items" => [{"columns" => [{"items" => [{"actions" => [{"data" => {"action_id" => "FS_SERVICE_BOT_MSTEAMS_CLOSE_POPUP", "msteams" => {"type" => "task/fetch"}}, "title" => "Close", "type" => "Action.Submit"}], "horizontalAlignment" => "Left", "type" => "ActionSet"}], "type" => "Column", "width" => "auto"}], "type" => "ColumnSet"}] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => {"width" => "Full"}}}}, type: "continue"}, responseType: "task"}}
  end
end
