# frozen_string_literal: true
module RaiseTicketFeedbackHelper
  def payload
    {
      "app_users": [
        {
          "role": 1,
          "user_id": 7839866231327244000,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231327243000,
            "name": "shireesha.kallamadi",
            "is_bot": false,
            "profile_unique_id": "sample@freshservice.com",
            "external_user_id": "U03SVUDGAMU"
          },
          "external_user_id": "7839866231327243992"
        }
      ],
      "client": {
        "channel_unique_id": "T03T50Y0QAY",
        "account_id": 1,
        "account_domain": "share-shireesha.freshttl.com",
        "account_cname": "",
        "org_id": 464025118475110400,
        "name": "share ws",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326593622
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": false,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1660148197.922229",
            "app_unfurl": false,
            "channelId": "D03SN05Q9KR"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "3923164257395.3923032024372.fe22f17ac8a20504f5856a119a74925d",
          "channel": {
            "name": "directmessage",
            "id": "D03SN05Q9KR"
          },
          "team": {
            "domain": "sharews",
            "id": "T03T50Y0QAY",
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
            "text": "*Please tell me why I could not help you.*",
            "botId": "B03T2H26EMQ",
            "locked": false,
            "wibblr": false,
            "unfurlMedia": false,
            "item": nil,
            "edited": nil,
            "blocks": [
              {
                "blockId": "+i3x",
                "text": {
                  "text": "*Please tell me why I could not help you.*",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "D1ec",
                "text": {
                  "text": "Your feedback will help improve the quality of suggestions.",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "UJl",
                "elements": [
                  {
                    "confirm": nil,
                    "initialOption": nil,
                    "options": [
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Responses shown were completely unrelated to the query.",
                          "type": "plain_text"
                        },
                        "value": "{\"trace_id\":\"b49ef70f-dc6c-4e61-8ed3-b2bf8c631d01\",\"query_text\":\"mac issues\",\"feedback\":\"irrelevant_intent\"}",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Responses shown were related to the query, but not what I am looking for.",
                          "type": "plain_text"
                        },
                        "value": "{\"trace_id\":\"b49ef70f-dc6c-4e61-8ed3-b2bf8c631d01\",\"query_text\":\"mac issues\",\"feedback\":\"shown_irrelevant_responses\"}",
                        "url": nil
                      }
                    ],
                    "actionId": "FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM",
                    "type": "radio_buttons"
                  }
                ],
                "type": "actions"
              }
            ],
            "parentUserId": nil,
            "team": "T03T50Y0QAY",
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
            "user": "U03TS8DM448",
            "username": nil,
            "ts": "1660148197.922229"
          },
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T03T50Y0QAY/3923261095090/B9PmlzjdFisbnIVr7XqXaJHg",
          "view": nil,
          "enterpriseInstall": false,
          "state": {
            "values": {
              "feedback_response": {
                "FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM": {
                  "selectedTime": nil,
                  "selectedConversation": nil,
                  "selectedChannel": nil,
                  "selectedOptions": nil,
                  "selectedUsers": nil,
                  "selectedChannels": nil,
                  "selectedUser": nil,
                  "type": "radio_buttons",
                  "selectedDate": nil,
                  "selectedConversations": nil,
                  "value": nil,
                  "selectedOption": {
                    "text": {
                      "emoji": true,
                      "text": "Responses shown were related to the query, but not what I am looking for.",
                      "type": "plain_text"
                    },
                    "value": "{\"trace_id\":\"b49ef70f-dc6c-4e61-8ed3-b2bf8c631d01\",\"query_text\":\"mac issues\",\"feedback\":\"shown_irrelevant_responses\"}"
                  }
                }
              }
            }
          },
          "user": {
            "teamId": "T03T50Y0QAY",
            "name": "shireesha.kallamadi",
            "id": "U03SVUDGAMU",
            "username": "shireesha.kallamadi"
          },
          "actions": [
            {
              "initialOption": nil,
              "initialConversations": nil,
              "selectedChannel": nil,
              "type": "radio_buttons",
              "selectedDate": nil,
              "selectedConversations": nil,
              "initialChannel": nil,
              "selectedConversation": nil,
              "selectedOptions": nil,
              "text": nil,
              "placeholder": nil,
              "value": nil,
              "actionTs": "1660148220.069327",
              "selectedTime": nil,
              "minQueryLength": nil,
              "selectedUsers": nil,
              "initialConversation": nil,
              "selectedChannels": nil,
              "selectedUser": nil,
              "initialUser": nil,
              "selectedOption": {
                "text": {
                  "emoji": true,
                  "text": "Responses shown were related to the query, but not what I am looking for.",
                  "type": "plain_text"
                },
                "value": "{\"trace_id\":\"b49ef70f-dc6c-4e61-8ed3-b2bf8c631d01\",\"query_text\":\"mac issues\",\"feedback\":\"shown_irrelevant_responses\"}"
              },
              "url": nil,
              "initialDate": nil,
              "initialUsers": nil,
              "blockId": "UJl",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": "FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "c03a92a4-6549-4daf-9cda-0ba8181ac478",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end
end
