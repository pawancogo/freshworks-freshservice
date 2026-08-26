# frozen_string_literal: true
module OpenApprovalStatusFormPayloadHelper
  def open_approval_status_form_params(email_id:, ticket_id:, approval_id: nil, approvable_type: nil)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": email_id,
            "external_user_id": "347866a8-d4d2-456e-aad8-e9307aab3911"
          },
          "user_id": "7839866231327250543"
        }
      ],
      "client": {
        "account_id": 1,
        "channel_id": "7839866231326590640",
        "organisation_id": "460372376810632643"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "task/fetch",
        "scope": "personal",
        "action_id": "invoke",
        "payload": {
          "name": "task/fetch",
          "type": "invoke",
          "timestamp": "2022-09-16T05:49:30.189Z",
          "localTimestamp": "2022-09-16T05:49:30.189Z",
          "id": "f:aa9e32ea-9cb2-a110-76fa-a865fe29e7fc",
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
            },
            "legacy": {
              "replyToId": "1:1hG4_JkHMfQA8IUH4Z57QIiedEqHpm0-WHKzwCogfLGM"
            }
          },
          "replyToId": "1663307160671",
          "value": {
            "data": {
              "action_id": "FS_SERVICE_BOT_OPEN_APPROVAL_STATUS_FORM_IN_DM",
              "ticket_id": ticket_id,
              "type": "task/fetch",
              "approval_id": approval_id,
              "approvable_type": approvable_type
            },
            "context": {
              "theme": "default"
            }
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "rawTimestamp": "2022-09-16T05:49:30.189Z",
          "rawLocalTimestamp": "2022-09-16T11:19:30.189+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1663307371487,
      "request_id": "55ca69b0-3583-11ed-9a5c-dd921dd5237e",
      "version": "channel"
    }.with_indifferent_access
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
              "first_name": "sravanfreshttl",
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

  def approval_latest_remark(approval:)
    approval.latest_remark.to_s.truncate(500, separator: '').presence || '--'
  end
end
