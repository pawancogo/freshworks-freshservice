# frozen_string_literal: true
module OpenApprovalStatusModalPayloadHelper
  def open_approval_status_modal_params(email_id:, ticket_id:, approval_id: nil, approvable_type: nil)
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
            "name": "Sravan Freshttl",
            "is_bot": false,
            "profile_unique_id": "#{email_id}",
            "external_user_id": "U03QQATE4DT"
          },
          "external_user_id": "7839866231327254948"
        }
      ],
      "client": {
        "channel_unique_id": "T03QT7KHCF5",
        "account_id": 940000002,
        "account_domain": "sravan.freshttl.com",
        "account_cname": "",
        "org_id": 460350611790661250,
        "name": "freshttl",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326596000
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": false,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1666255050.692619",
            "app_unfurl": false,
            "channelId": "D03QLM8KETY"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "4252249312020.3843257590515.f4926b7890f2cbeb28f6e66a0d280f0d",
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
            "text": "This content can't be displayed.",
            "botId": "B03R5UP1V7B",
            "locked": false,
            "wibblr": false,
            "unfurlMedia": false,
            "item": nil,
            "edited": nil,
            "blocks": [
              {
                "blockId": "oxi3",
                "text": {
                  "text": "*Support* added a comment to the ticket",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "k8UW/",
                "text": {
                  "text": "<https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "rLnu",
                "text": {
                  "text": "*t*",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "ASRS",
                "text": {
                  "text": "*Public note:*\n test",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "wW3g",
                "elements": [
                  {
                    "confirm": nil,
                    "actionId": "{\"ticket_id\":#{ticket_id},\"approval_id\": #{approval_id}, \"approvable_type\": #{approvable_type}, \"action_id\":\"FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM\"}",
                    "style": "primary",
                    "text": {
                      "emoji": true,
                      "text": "Update",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"ticket_id\":48}",
                    "url": nil
                  }
                ],
                "type": "actions"
              }
            ],
            "parentUserId": nil,
            "team": "T03QT7KHCF5",
            "user": "U03QT9QUTB4",
            "username": nil,
            "ts": "1666255050.692619"
          },
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T03QT7KHCF5/4243178056214/cwvPpTJ3zBNyryahxEp1mjvL",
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
              "type": "button",
              "text": {
                "emoji": true,
                "text": "Update",
                "type": "plain_text"
              },
              "placeholder": nil,
              "value": button_action_value(ticket_id, approval_id, approvable_type) ,
              "actionTs": "1666255054.541720",
              "actionId": "{\"ticket_id\":#{ticket_id},\"approval_id\": #{approval_id}, \"action_id\":\"FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM\"}"
            }
          ]
        },
        "action_id": "UNKNOWN"
      },
      "channel_type": "SLACK",
      "request_id": "6a8a6875-e79b-4faa-9c02-8d9c7697f689",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end

  def button_action_value(ticket_id, approval_id, approvable_type)
    value = {}
    value[:ticket_id] = ticket_id
    value[:approval_id] = approval_id if approval_id.present?
    value[:approvable_type] = approvable_type if approvable_type.present?
    value.to_json
  end

  def channel_user_response
    {
      "api_version": "1.0",
      "data": {
        "item": {
          "id": "4006249686",
          "email": "sravanfreshttl@5rtlmc.onmicrosoft.com",
          "realms": {
            "freshservice": {
              "first_name": "sravan",
              "last_name": "dev",
              "status": "0",
              "role": "0",
              "deleted": false,
              "fw_user_id": "489740504755978426"
            },
            "ms_teams": {
              "first_name": "FNU",
              "middle_name": "LNU",
              "status": "2",
              "role": "1",
              "deleted": false,
              "realm_user_id": "aae8c58c-d88d-4b77-b99e-69cbda4bd9fd"
            },
            "slack": {
              "first_name": "sample user",
              "profile_image_url": "https://secure.gravatar.com/avatar/cee1f36884c0c28660ddb668b61a0184.jpg?s=48&d=https%3A%2F%2Fa.slack-edge.com%2Fdf10d%2Fimg%2Favatars%2Fava_0004-48.png",
              "status": "1",
              "role": "2",
              "deleted": false,
              "realm_user_id": "U03QQATE4DT"
            }
          }
        }
      }
    }
  end
end
