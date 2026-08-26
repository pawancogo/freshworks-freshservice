# frozen_string_literal: true
module AskAdviceHelper
  def payload(action_id:, value:, query_text: nil, scope: 'DM')
    {
      "app_users": [
        {
          "role": 2,
          "user_id": 3,
          "profile": {
            "is_oauth_done": 1,
            "bot": false,
            "profile_id": 84213,
            "name": "Rehaan Haider",
            "is_bot": false,
            "profile_unique_id": "#{@agent.email}",
            "external_user_id": "U025UUP1G9J"
          }
        }
      ],
      "client": {
        "channel_unique_id": "T01E2HECPHA",
        "account_id": "#{@account.id}",
        "account_domain": "suryabot-jun-3-prestaging.freshmrr.com",
        "account_cname": "",
        "org_id": 320442483083144950,
        "name": "fs-bifrost-test",
        "owner_application_id": 3,
        "channel_id": 1569,
        "application_id": 15
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": true,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1624535120.014800",
            "app_unfurl": false,
            "channelId": "C01E91SUJ7K"
          },
          "apiAppId": "A0147QT6QJ0",
          "enterprise": nil,
          "triggerId": "2206776142115.1478592431588.068e7ebbaebc56477e93d8bb21edb5ec",
          "channel": {
            "name": "va-for-slack",
            "id": "C01E91SUJ7K"
          },
          "team": {
            "domain": "fs-bifrost-test",
            "id": "T01E2HECPHA",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "block_actions",
          "message": nil,
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T01E2HECPHA/2230263440320/x0SvuRBEr5CUcsYByJEwTPOA",
          "view": nil,
          "enterpriseInstall": false,
          "state": {
            "values": {}
          },
          "user": {
            "teamId": "T01E2HECPHA",
            "name": "sivakumar.arumugam",
            "id": "U025UUP1G9J",
            "username": "rehaan.haider"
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
                "text": ":one:",
                "type": "plain_text"
              },
              "placeholder": nil,
              "actionTs": "1624535132.115226",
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
              "blockId": "/6I2f",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": action_id,
              "value": value
            }
          ]
        },
        "action_id": action_id,
        "scope": scope
      },
      "channel_type": "SLACK",
      "request_id": "05637629-afb1-4cf7-b08b-f7825adcdede",
      "version": "channel",
      "id": "slack",
      "message": {
        "content": {
          "text": query_text
        }
      }
    }.with_indifferent_access
  end

  def freddy_payload(query_text:, contains_attachment: nil)
    {
      params: { "channel_message_id": "1622812753.000800", "group_id": 1401, "actor_user": {"role": 1, "user_id": 107898, "profile": {"is_bot": false, "name": "Gnanasuriyan Gnanaoli", "external_user_id": "U01H2FWMTK3", "profile_id": 84144, "is_oauth_done": 1, "profile_unique_id": "sample@freshservice.com", "bot": false}}, "event": "APP_MENTION", "channel_type": "SLACK", "client": {"name": "fs-bifrost-test", "account_domain": "suryabot-jun-3-prestaging.freshmrr.com", "account_cname": "", "channel_unique_id": "T01E2HECPHA", "owner_application_id": 3, "account_id": 1, "channel_id": 7839866231326566167, "org_id": 320442483083144950, "application_id": 15}, "request_id": "0737885b-4d6b-42a7-8125-81dd674e8c7a", "metadata": {"requestTag": "0737885b-4d6b-42a7-8125-81dd674e8c7a"}, "message": {"values": {}, "content": {"text": query_text, "type": "TEXT"}}, "received_at": 1622812753872, "version": "channel", "id": "slack", "format": "json", "controller": "channel/message", "action": "message"},
      request_id: "3693cc1f-adff-4a98-b387-c8fa5d909f9c",
      payload: {query_text: query_text, intent_preferences: {smalltalk_enabled: false, static_actions_enabled: false, contains_attachment: contains_attachment}, channel_context: {event_type: :app_mention, channel_message_id: "1622812753.000800", channel_thread_id: 12345, group_id: 1401, scope: "GROUP"}}
    }
  end

  def teams_payload(action_id:, freddy_ui_action:, query_text: nil, excluded_ids: nil, scope: 'personal', group_id: nil)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": User.current.email,
            "external_user_id": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "user_id": "7839866231327250543"
        }
      ],
      "client": {
        "account_id": 1,
        "channel_id": "1234",
        "organisation_id": "460372376810632643"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "submit",
        "scope": scope,
        "action_id": "message",
        "payload": {
          "type": "message",
          "timestamp": "2023-02-08T07:07:10.169Z",
          "localTimestamp": "2023-02-08T07:07:10.169Z",
          "id": "f:a80145e0-502a-140a-4b39-e72c75821123",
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
            "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2;messageid=1682572870834"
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
              "name": "message"
            },
            "legacy": {
              "replyToId": "1:1opwKpH5Zad-PM4trFtdJen_5T9K7vVy_-2RksHqokkg"
            }
          },
          "replyToId": "1675780018385",
          "value": {
            "freddy_ui_action": freddy_ui_action,
            "trace_id": "1234",
            "action_id": action_id,
            "conversation_id": "1234",
            "excluded_ids": excluded_ids,
            "query_text": query_text,
            "event_type": 'message_received'
          }.merge(group_id: group_id),
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2023-02-08T07:07:10.169Z",
          "rawLocalTimestamp": "2023-02-08T12:37:10.169+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1675840031156,
      "request_id": "35068ba0-a77f-11ed-b6a6-2d72ef6d85fd",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end
end
