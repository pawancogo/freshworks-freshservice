# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RecentConversations do
  include GroupHelper
  include NoteHelper
  include TicketHelper

  before do
    @agent.make_current
    @user = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    Account.current.main_portal_from_cache.make_current
  end

  def expected_conversations(user_name, date, body)
    [
      {
        name: user_name,
        created_at: date,
        comments: body.to_s.truncate(1000, separator: '').presence,
        is_private: false
      }
    ]
  end

  def open_conversation_form_params(ticket)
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
            "name": "rehaan.haider",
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
        "account_domain": "share-rehaan.freshttl.com",
        "account_cname": "",
        "org_id": 464025118475110400,
        "name": "share ws",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326594000
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": false,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1665126441.800859",
            "app_unfurl": false,
            "channelId": "D03SN05Q9KR"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "4189289675826.3923032024372.a70f71b6adb80632f771a43c1b7b8863",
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
            "text": "*Support* requested for your approval <https://localhost.freshservice-dev.com/public/approvals/token?value=dummyCJhbGciOiJIUzI1NiJ9.WzI1MixmYWxzZSwxNjY1MTIxNTA3XQ.hnP6GYIpHScbZGvygZ__EPyMoKhsbKY1Q_DNHXkIHok|*[#CHN-10]*> subject subject subject subject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subje... *Status*: Open *Priority:* Low *Impact:* Low *Planned Start Date :* Mon, 10 Oct, 2022 at 00:30 *Planned Start Date :* Mon, 24 Oct, 2022 at 00:45 *Approval Requested by:* Support *Change Requester:* Sample",
            "botId": "B03T2H26EMQ",
            "locked": false,
            "wibblr": false,
            "unfurlMedia": false,
            "item": nil,
            "edited": nil,
            "blocks": [
              {
                "blockId": "zVY+",
                "text": {
                  "text": "*Support* requested for your approval",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "8mxe",
                "type": "divider"
              },
              {
                "blockId": "WtPIO",
                "text": {
                  "text": "<https://localhost.freshservice-dev.com/public/approvals/token?value=dummyCJhbGciOiJIUzI1NiJ9.WzI1MixmYWxzZSwxNjY1MTIxNTA3XQ.hnP6GYIpHScbZGvygZ__EPyMoKhsbKY1Q_DNHXkIHok|*[#CHN-10]*>",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "nmG1",
                "text": {
                  "text": "subject subject subject",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "PJJF",
                "text": {
                  "text": "subject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subje...",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "/Ek",
                "text": nil,
                "type": "section",
                "fields": [
                  {
                    "text": "*Status*: Open",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  {
                    "text": "*Priority:* Low",
                    "type": "mrkdwn",
                    "verbatim": false
                  }
                ],
                "accessory": nil
              },
              {
                "blockId": "Y4ve=",
                "text": nil,
                "type": "section",
                "fields": [
                  {
                    "text": "*Impact:* Low",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  {
                    "text": "*Planned Start Date :* Mon, 10 Oct, 2022 at 00:30",
                    "type": "mrkdwn",
                    "verbatim": false
                  }
                ],
                "accessory": nil
              },
              {
                "blockId": "FWB9H",
                "text": nil,
                "type": "section",
                "fields": [
                  {
                    "text": "*Planned Start Date :* Mon, 24 Oct, 2022 at 00:45",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  {
                    "text": "*Approval Requested by:* Support",
                    "type": "mrkdwn",
                    "verbatim": false
                  }
                ],
                "accessory": nil
              },
              {
                "blockId": "8VD",
                "text": nil,
                "type": "section",
                "fields": [
                  {
                    "text": "*Change Requester:* Sample",
                    "type": "mrkdwn",
                    "verbatim": false
                  }
                ],
                "accessory": nil
              },
              {
                "blockId": "UWnEC",
                "type": "divider"
              },
              {
                "blockId": "E/17z",
                "elements": [
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_SLACK_OPEN_APPROVE_FORM_IN_DM",
                    "style": "primary",
                    "text": {
                      "emoji": true,
                      "text": "Approve",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"approval_id\":25}",
                    "url": nil
                  },
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_SLACK_OPEN_REJECT_FORM_IN_DM",
                    "style": "danger",
                    "text": {
                      "emoji": true,
                      "text": "Reject",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"approval_id\":2}",
                    "url": nil
                  },
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM",
                    "style": "primary",
                    "text": {
                      "emoji": true,
                      "text": "Conversations / Reply to ticket",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"approval_id\":252}",
                    "url": nil
                  },
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_FORM_IN_DM",
                    "style": nil,
                    "text": {
                      "emoji": true,
                      "text": "Approval status",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"approval_i\":252}",
                    "url": nil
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
            "ts": "1665126441.800859"
          },
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T03T50Y0QAY/4201927558145/T7CJe1zcmDaurGLmuxVTNGZx",
          "view": nil,
          "enterpriseInstall": false,
          "state": {
            "values": {}
          },
          "user": {
            "teamId": "T03T50Y0QAY",
            "name": "rehaan.haider",
            "id": "U03SVUDGAMU",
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
                "text": "Conversations / Reply to ticket",
                "type": "plain_text"
              },
              "placeholder": nil,
              "value": "{\"ticket_id\": #{ticket.display_id}}",
              "actionTs": "1665131173.874495",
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
              "blockId": "E/17z",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "0f366891-ba52-4ea3-af33-3700b2f057b6",
      "version": "channel",
      "format": "json",
      "controller": "channel/service_bot/experience",
      "action": "create",
      "id": "slack",
      "experience": {
        "app_users": [
          {
            "role": 1,
            "user_id": 7839866231327244000,
            "profile": {
              "is_oauth_done": 1,
              "timezone": "Asia/Kolkata",
              "bot": false,
              "profile_id": 7839866231327243000,
              "name": "rehaan.haider",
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
          "account_domain": "share-rehaan.freshttl.com",
          "account_cname": "",
          "org_id": 464025118475110400,
          "name": "share ws",
          "owner_application_id": 3,
          "application_id": 15,
          "channel_id": 7839866231326594000
        },
        "action_block": {
          "payload_type": "block_actions",
          "payload": {
            "container": {
              "ephemeral": false,
              "attachmentId": nil,
              "text": nil,
              "type": "message",
              "messageTs": "1665126441.800859",
              "app_unfurl": false,
              "channelId": "D03SN05Q9KR"
            },
            "apiAppId": "A01JPL1QGSK",
            "enterprise": nil,
            "triggerId": "4189289675826.3923032024372.a70f71b6adb80632f771a43c1b7b8863",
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
              "text": "*Support* requested for your approval <https://localhost.freshservice-dev.com/public/approvals/token?value=dummyCJhbGciOiJIUzI1NiJ9.WzI1MixmYWxzZSwxNjY1MTIxNTA3XQ.hnP6GYIpHScbZGvygZ__EPyMoKhsbKY1Q_DNHXkIHok|*[#CHN-10]*> subject subject subject subject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subje... *Status*: Open *Priority:* Low *Impact:* Low *Planned Start Date :* Mon, 10 Oct, 2022 at 00:30 *Planned Start Date :* Mon, 24 Oct, 2022 at 00:45 *Approval Requested by:* Support *Change Requester:* Sample",
              "botId": "B03T2H26EMQ",
              "locked": false,
              "wibblr": false,
              "unfurlMedia": false,
              "item": nil,
              "edited": nil,
              "blocks": [
                {
                  "blockId": "zVY+",
                  "text": {
                    "text": "*Support* requested for your approval",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  "type": "section",
                  "fields": nil,
                  "accessory": nil
                },
                {
                  "blockId": "8mxe",
                  "type": "divider"
                },
                {
                  "blockId": "WtPIO",
                  "text": {
                    "text": "<https://localhost.freshservice-dev.com/public/approvals/token?value=dummyCJhbGciOiJIUzI1NiJ9.WzI1MixmYWxzZSwxNjY1MTIxNTA3XQ.hnP6GYIpHScbZGvygZ__EPyMoKhsbKY1Q_DNHXkIHok|*[#CHN-10]*>",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  "type": "section",
                  "fields": nil,
                  "accessory": nil
                },
                {
                  "blockId": "nmG1",
                  "text": {
                    "text": "subject subject subject",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  "type": "section",
                  "fields": nil,
                  "accessory": nil
                },
                {
                  "blockId": "PJJF",
                  "text": {
                    "text": "subject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subject subjectsubject subje...",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  "type": "section",
                  "fields": nil,
                  "accessory": nil
                },
                {
                  "blockId": "/Ek",
                  "text": nil,
                  "type": "section",
                  "fields": [
                    {
                      "text": "*Status*: Open",
                      "type": "mrkdwn",
                      "verbatim": false
                    },
                    {
                      "text": "*Priority:* Low",
                      "type": "mrkdwn",
                      "verbatim": false
                    }
                  ],
                  "accessory": nil
                },
                {
                  "blockId": "Y4ve=",
                  "text": nil,
                  "type": "section",
                  "fields": [
                    {
                      "text": "*Impact:* Low",
                      "type": "mrkdwn",
                      "verbatim": false
                    },
                    {
                      "text": "*Planned Start Date :* Mon, 10 Oct, 2022 at 00:30",
                      "type": "mrkdwn",
                      "verbatim": false
                    }
                  ],
                  "accessory": nil
                },
                {
                  "blockId": "FWB9H",
                  "text": nil,
                  "type": "section",
                  "fields": [
                    {
                      "text": "*Planned Start Date :* Mon, 24 Oct, 2022 at 00:45",
                      "type": "mrkdwn",
                      "verbatim": false
                    },
                    {
                      "text": "*Approval Requested by:* Support",
                      "type": "mrkdwn",
                      "verbatim": false
                    }
                  ],
                  "accessory": nil
                },
                {
                  "blockId": "8VD",
                  "text": nil,
                  "type": "section",
                  "fields": [
                    {
                      "text": "*Change Requester:* Sample",
                      "type": "mrkdwn",
                      "verbatim": false
                    }
                  ],
                  "accessory": nil
                },
                {
                  "blockId": "UWnEC",
                  "type": "divider"
                },
                {
                  "blockId": "E/17z",
                  "elements": [
                    {
                      "confirm": nil,
                      "actionId": "FS_SERVICE_BOT_SLACK_OPEN_APPROVE_FORM_IN_DM",
                      "style": "primary",
                      "text": {
                        "emoji": true,
                        "text": "Approve",
                        "type": "plain_text"
                      },
                      "type": "button",
                      "value": "{\"approval\":252}",
                      "url": nil
                    },
                    {
                      "confirm": nil,
                      "actionId": "FS_SERVICE_BOT_SLACK_OPEN_REJECT_FORM_IN_DM",
                      "style": "danger",
                      "text": {
                        "emoji": true,
                        "text": "Reject",
                        "type": "plain_text"
                      },
                      "type": "button",
                      "value": "{\"approva\":252}",
                      "url": nil
                    },
                    {
                      "confirm": nil,
                      "actionId": "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM",
                      "style": "primary",
                      "text": {
                        "emoji": true,
                        "text": "Conversations / Reply to ticket",
                        "type": "plain_text"
                      },
                      "type": "button",
                      "value": "{\"appr\":252}",
                      "url": nil
                    },
                    {
                      "confirm": nil,
                      "actionId": "FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_FORM_IN_DM",
                      "style": nil,
                      "text": {
                        "emoji": true,
                        "text": "Approval status",
                        "type": "plain_text"
                      },
                      "type": "button",
                      "value": "{\"appro\":252}",
                      "url": nil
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
              "ts": "1665126441.800859"
            },
            "token": "dummy",
            "responseUrl": "https://hooks.slack.com/actions/T03T50Y0QAY/4201927558145/T7CJe1zcmDaurGLmuxVTNGZx",
            "view": nil,
            "enterpriseInstall": false,
            "state": {
              "values": {}
            },
            "user": {
              "teamId": "T03T50Y0QAY",
              "name": "rehaan.haider",
              "id": "U03SVUDGAMU",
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
                  "text": "Conversations / Reply to ticket",
                  "type": "plain_text"
                },
                "placeholder": nil,
                "value": "{\"a\":252}",
                "actionTs": "1665131173.874495",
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
                "blockId": "E/17z",
                "confirm": nil,
                "initialTime": nil,
                "initialChannels": nil,
                "initialOptions": nil,
                "actionId": "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM"
              }
            ]
          },
          "action_id": "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM",
          "scope": "DM"
        },
        "channel_type": "SLACK",
        "request_id": "0f366891-ba52-4ea3-af33-3700b2f057b6"
      }
    }.with_indifferent_access
  end

  def date(node_date)
    (Date.current.year == node_date.year) ? node_date.strftime('%a, %b %-d %l:%M %p') : node_date.strftime('%a, %Y, %b %-d %l:%M %p')
  end

  context 'when note source is email or note' do
    it 'returns the items conversation' do
      ticket = create_ticket({ requester_id: @user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      note = create_note({ source: 2, ticket_id: ticket.id, user_id: @user.id, body: 'Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.' })
      conversation_data = ServiceBot::ExperienceHandler::Slack::RecentConversations.new(notes: [ticket.notes[1]]).recent_conversations
      expect(expected_conversations(ServiceBot::Slack::UserInfo.new(params: { user_email: @user.email }).call[:user_handle] || User.find_by(id: @user.id).name, date(note.created_at), note.body)).to eq(conversation_data)
    end
  end
  context 'when note date years ago' do
    it 'returns the date with year' do
      ticket = create_ticket({ requester_id: @user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      note = create_note({ source: 2, ticket_id: ticket.id, user_id: @user.id, body: 'happy', created_at: Time.now.utc.years_ago(1) })
      conversation_data = ServiceBot::ExperienceHandler::Slack::RecentConversations.new(notes: [ticket.notes[1]]).recent_conversations
      expect(expected_conversations(ServiceBot::Slack::UserInfo.new(params: { user_email: @user.email }).call[:user_handle] || User.find_by(id: @user.id).name, date(note.created_at), note.body)).to eq(conversation_data)
      expect(expected_conversations(ServiceBot::Slack::UserInfo.new(params: { user_email: @user.email }).call[:user_handle] || User.find_by(id: @user.id).name, date(note.created_at), note.body).size).to eq(1)
    end
  end
  context 'when note source is not email or note' do
    it 'returns the empty collection' do
      conversation_data = ServiceBot::ExperienceHandler::Slack::RecentConversations.new(notes: []).recent_conversations
      expect(conversation_data.size).to eq(0)
    end

    it 'returns the date with year' do
      user_response = { "api_version" => "1.0", "data" => { "item" => { "id" => "4006249685", "email" => "shyam.sundar@freshworks.com", "realms" => { "freshservice" => { "first_name" => "Shyam", "last_name" => "Sundar", "status" => "0", "role" => "0", "deleted" => false, "fw_user_id" => "487923047444679251" }, "slack" => {} } } } }.with_indifferent_access
      expect(ServiceBot::Slack::UserInfo.new(params: { user_email: @user.email }).send(:build_response, user_response)).to eq({})
    end

  end

end
