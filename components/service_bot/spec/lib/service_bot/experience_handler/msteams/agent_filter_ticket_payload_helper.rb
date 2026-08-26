# frozen_string_literal: true

module AgentFilterTicketPayloadHelper
  def payload(status: nil, priority: nil, group_id: nil)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": User.current.email,
            "external_user_id": "123"
          },
          "user_id": "7839866231327299290"
        }
      ],
      "client": {
        "account_id": Account.current.id,
        "channel_id": "7839866231326602959",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "group_id": group_id,
        "payload_type": "submit",
        "scope": "personal",
        "action_id": "message",
        "payload": {
          "type": "message",
          "timestamp": "2023-05-11T12:26:03.990Z",
          "localTimestamp": "2023-05-11T12:26:03.990Z",
          "id": "f:63d4930b-c247-76c7-0a50-f626fed85224",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1qpYmJ9T7Ra25B5u4ugkvcOJXleQqapWLh95911Hcll5Tm1_ZBVQeh1E8hsErU_vmIRavTITaMnfUahKfZM89Kg",
            "name": "Rehaan  Haider",
            "aadObjectId": "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "a:1tRCPZ5V4_F74fXDMNDufUJa6aC2cg7jZX5YQ0zbvnBf2MQt4RsNUH9P5xZwpeC1briHUxRLuAxCWIXcO-zr70LC8_mBorhCKXesN2G_zcBlS6Nol3cBwgjBTRDJadNw6"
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
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "message"
            },
            "legacy": {
              "replyToId": "1:1434ptaqMTEF-wUZomB3S5Bv9zyybecaPxw6gNDZS5u8"
            }
          },
          "replyToId": "1683807934109",
          "value": {
            "action_id": "FS_SERVICE_BOT_MSTEAMS_AGENT_FILTER_TICKETS",
            "priority": priority,
            "status": status
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "product": "FRESHSERVICE",
          "isAction": true,
          "rawTimestamp": "2023-05-11T12:26:03.99Z",
          "rawLocalTimestamp": "2023-05-11T17:56:03.99+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1683807964365,
      "request_id": "ff5a61a0-eff6-11ed-8e92-154e45ec2132",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  def invalid_user_response
    { type: "AdaptiveCard", view: { cards: [{ "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sorry! Looks like you've lost the access to perform this action. Please contact your admin", "weight" => "Default", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "msteams" => {"width" => "Full"}, "version" => "1.4" }] } }
  end

  def tickets_not_present_response
    { type: "AdaptiveCard", view: { cards: [{ "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Looks like you don't have any tickets at the moment. It's time to take a break!", "weight" => "Default", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "msteams" => {"width" => "Full"}, "version" => "1.4" }] } }
  end

  def tickets_list_response(ticket, filter_message, scope: 'DM')
    { type: "AdaptiveCard", view: { cards: [{ "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => filter_message, "wrap" => true, "horizontalAlignment" => "left", "weight" => "Bolder", "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "spacing" => "ExtraLarge", "id" => "container_0", "isVisible" => true, "separator" => false, "items" => [{ "type" => "Container", "horizontalAlignment" => "Left", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => 8, "items" => [{ "type" => "Image", "url" => "https://localhost.freshgenie.com/images/virtual-agent/tickets.png", "altText" => "Ticket", "size" => "Small", "horizontalAlignment" => "Center" }] }, { "type" => "Column", "width" => 92, "items" => [{ "type" => "TextBlock", "text" => "#{ticket.human_display_id}", "size" => "Medium", "weight" => "Bolder" }, { "type" => "TextBlock", "text" => "sample", "maxLines" => 3, "wrap" => true, "spacing" => "None" }], "verticalContentAlignment" => "Center" }] }], "selectAction" => { "type" => "Action.Submit", "style" => "default", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "##{ticket.human_display_id}" }, "event_type" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_#{scope}", "query_text" => "##{ticket.human_display_id}" } } }] }] }] } }
  end
end
