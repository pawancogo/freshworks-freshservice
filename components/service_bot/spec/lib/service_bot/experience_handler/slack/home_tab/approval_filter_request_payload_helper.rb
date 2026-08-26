# frozen_string_literal: true
module ApprovalFilterRequestPayloadHelper
  def payload(params: nil, user_app_version: nil, client_version: nil)
    {
      "app_users": [
        {
          "role": 1,
          "user_id": 7839866231327255000,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231327255000,
            "name": "sravanfreshttl",
            "is_bot": false,
            "profile_unique_id": "sravanfreshttl@5rtlmc.onmicrosoft.com",
            "external_user_id": "U03QQATE4DT",
            "app_version": user_app_version || "2"
          },
          "external_user_id": "7839866231327254948"
        }
      ],
      "app_provider": {
        "provider_unique_id": "A01JPL1QGSK",
        "latest_version": {
          "scope": "channels:history,channels:read,channels:manage,chat:write,commands,groups:history,groups:read,groups:write,links:read,links:write,mpim:read,mpim:history,users:read,users:read.email,im:history,app_mentions:read",
          "user_scope": "channels:read,channels:write,chat:write,groups:read,groups:write",
          "version": "2"
        },
        "client_id": "[FILTERED]"
      },
      "client": {
        "channel_unique_id": "T03QT7KHCF5",
        "account_id": 940000002,
        "account_domain": "sravan.freshttl.com",
        "account_cname": "",
        "org_id": 460350611790661250,
        "name": "freshttl",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326593840,
        "user_app_version": client_version || "2"
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": false,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1665458968.116509",
            "app_unfurl": false,
            "channelId": "D03QLM8KETY"
          },
          "teamId": 'T03T50Y0QAY',
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "4187408807047.3843257590515.89b5bd93d9c2a5e2ef96430dc17ee029",
          "channel": {
            "name": "directmessage",
            "id": "D03QLM8KETY"
          },
          "team": {
            "domain": "dev-uvr4863",
            "id": "T03QT7KHCF5",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "block_actions",
          "message": {
            "itemType": nil,
            "attachments": nil,
            "unfurlLinks": false,
            "replyUsersCount": nil,
            "hidden": false,
            "upload": false,
            "purpose": nil,
            "channel": nil,
            "replyUsers": nil,
            "type": "message",
            "displayAsBot": false,
            "lastRead": nil,
            "subscribed": false,
            "file": nil,
            "starred": false,
            "subtype": nil,
            "clientMsgId": nil,
            "threadBroadcast": false,
            "intro": false,
            "pinnedTo": nil,
            "root": nil,
            "latestReply": nil,
            "inviter": nil,
            "text": "Here are a few article(s) related to your query",
            "botId": "B03R5UP1V7B",
            "locked": false,
            "wibblr": false,
            "unfurlMedia": false,
            "item": nil,
            "edited": nil,
            "blocks": [
              {
                "blockId": "abA",
                "text": {
                  "text": "*Here are a few article(s) related to your query*",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "s9ji",
                "type": "divider"
              },
              {
                "blockId": "bYTQC",
                "text": {
                  "text": ":book: <https://sravan.freshttl.com/support/solutions/articles/3?trace_id=58815e68-bc28-4e36-8e32-b46bd4d19556|*VPN*>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "1VANl",
                "text": {
                  "text": " VPN stands for \"Virtual Private Network\" and describes the opportunity to establish a protected network connection when using public networks. VPNs encrypt your internet traffic and disguise your online identity. This makes it more difficult for thi...",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "O5TP",
                "text": {
                  "text": "<https://sravan.freshttl.com/support/solutions/articles/3?trace_id=58815e68-bc28-4e36-8e32-b46bd4d19556|Read full article...>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "IP0d",
                "type": "divider"
              },
              {
                "blockId": "kZ07=",
                "text": {
                  "text": ":book: <https://sravan.freshttl.com/support/solutions/articles/5?trace_id=58815e68-bc28-4e36-8e32-b46bd4d19556|*VPN issue*>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "uVi",
                "text": {
                  "text": " This is test article for VPN\n\n",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "2DLt",
                "type": "divider"
              },
              {
                "blockId": "R1Gbc",
                "text": {
                  "text": ":book: <https://sravan.freshttl.com/support/solutions/articles/23?trace_id=58815e68-bc28-4e36-8e32-b46bd4d19556|*Wifi issues article, Wi-Fi technology may be used to provide local network and to devices that are within Wi-Fi range of one or more routers that are connected to the Internet.*>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "BRP",
                "text": {
                  "text": "  Wi-Fi technology may be used to provide local network and  to devices that are within Wi-Fi range of one or more routers that are connected to the Internet. The coverage of one or more interconnected access points (hotspots) can extend from an area...",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "OKm",
                "text": {
                  "text": "<https://sravan.freshttl.com/support/solutions/articles/23?trace_id=58815e68-bc28-4e36-8e32-b46bd4d19556|Read full article...>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "AU=vY",
                "type": "divider"
              },
              {
                "blockId": "BEG",
                "text": {
                  "text": "*If above doesn't help, you can also try below options:*",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "WJztB",
                "elements": [
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_DM",
                    "style": nil,
                    "text": {
                      "emoji": true,
                      "text": ":book:  More solution articles",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"group_id\":nil,\"parent_thread_id\":nil,\"trace_id\":\"58815e68-bc28-4e36-8e32-b46bd4d19556\",\"query_text\":\"vpn\",\"is_helpful\":false,\"excluded_ids\":[3,5,23],\"conversation_id\":\"1ae01332-57f6-49a1-b2eb-154c108015cf\"}",
                    "url": nil
                  },
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM",
                    "style": nil,
                    "text": {
                      "emoji": true,
                      "text": "Search service items",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"group_id\":nil,\"parent_thread_id\":nil,\"trace_id\":\"58815e68-bc28-4e36-8e32-b46bd4d19556\",\"query_text\":\"vpn\",\"is_helpful\":false,\"conversation_id\":\"1ae01332-57f6-49a1-b2eb-154c108015cf\"}",
                    "url": nil
                  },
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM",
                    "style": nil,
                    "text": {
                      "emoji": true,
                      "text": "Raise a Ticket",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM\",\"group_id\":nil,\"parent_thread_id\":nil,\"trace_id\":\"58815e68-bc28-4e36-8e32-b46bd4d19556\",\"query_text\":\"vpn\",\"is_helpful\":false,\"ask_feedback\":true}",
                    "url": nil
                  }
                ],
                "type": "actions"
              }
            ],
            "parentUserId": nil,
            "team": "T03QT7KHCF5",
            "xfiles": nil,
            "icons": nil,
            "botLink": nil,
            "replyCount": nil,
            "replies": nil,
            "files": nil,
            "topic": nil,
            "reactions": nil,
            "botProfile": nil,
            "comment": nil,
            "threadTs": nil,
            "user": "U03QT9QUTB4",
            "username": nil,
            "ts": "1665458968.116509"
          },
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T03QT7KHCF5/4201882939923/lUP1ZImffgxShZwNP01BIWNG",
          "view": nil,
          "enterpriseInstall": false,
          "state": {
            "values": {}
          },
          "user": {
            "teamId": "T03QT7KHCF5",
            "name": "sravanfreshttl",
            "id": "U03QQATE4DT",
            "username": "sravanfreshttl"
          },
          "actions": [
            {
              "initialOption": nil,
              "initialConversations": nil,
              "selectedChannel": nil,
              "type": "button",
              "selectedDate": nil,
              "selectedConversations": nil,
              "initialChannel": nil,
              "selectedConversation": nil,
              "selectedOptions": nil,
              "text": {
                "emoji": true,
                "text": ":book:  More solution articles",
                "type": "plain_text"
              },
              "placeholder": nil,
              "value": button_action_value(params).to_json,
              "actionTs": "1665458971.181464",
              "selectedTime": nil,
              "minQueryLength": nil,
              "selectedUsers": nil,
              "initialConversation": nil,
              "selectedChannels": nil,
              "selectedUser": nil,
              "initialUser": nil,
              "selectedOption": nil,
              "url": nil,
              "initialDate": nil,
              "initialUsers": nil,
              "blockId": "WJztB",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": "SERVICEBOT_HOME_PAGE_LOAD"
            }
          ]
        },
        "action_id": "SERVICEBOT_HOME_PAGE_LOAD",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "79ac2f9e-81f1-4e45-a63d-e512a974e7a3",
      "version": "channel",
      "id": "slack"
    }
  end

  def button_action_value(params)
    { filter_type: "approvals" }.tap do |output|
      output[:per_page] = params[:per_page] if params && params[:per_page].present?
      output[:page] = params[:page] if params && params[:page].present?
    end
  end
end
