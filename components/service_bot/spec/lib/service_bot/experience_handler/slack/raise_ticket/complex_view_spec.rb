# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView do
  include WorkspaceHelper

  # rubocop:disable Cop/CopDisableFinder, Style/WordArray
  def params
    {
      "app_users": [
        {
          "role": 1,
          "user_id": 7839866231326643084,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231326643004,
            "name": "sample@freshservice.com",
            "is_bot": false,
            "profile_unique_id": "sample@freshservice.com",
            "external_user_id": "U029VB1PUSF"
          }
        }
      ],
      "client": {
        "channel_unique_id": "T029NCQJDAA",
        "account_id": 1,
        "account_domain": "surya-servicebot-staging-aug-2.freshmrr.com",
        "account_cname": "",
        "org_id": 342181577263614195,
        "name": "surya-freshmrr-service-bot-staging",
        "owner_application_id": 3,
        "channel_id": 7839866231326566167,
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
            "messageTs": "1628573961.001800",
            "app_unfurl": false,
            "channelId": "C029S4GA5M3"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "2369930122116.2328432625350.8b172cf9cfe082817656f36a9b290a1b",
          "channel": {
            "name": "va-for-slack-channels",
            "id": "C029S4GA5M3"
          },
          "team": {
            "domain": "suryafreshmrr-gvh1315",
            "id": "T029NCQJDAA",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "block_actions",
          "message": nil,
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS",
          "view": nil,
          "enterpriseInstall": false,
          "state": {
            "values": {
            }
          },
          "user": {
            "teamId": "T029NCQJDAA",
            "name": "gnanasuriyan.gnanaoli",
            "id": "U029VB1PUSF",
            "username": "gnanasuriyan.gnanaoli"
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
                "text": "Raise a Ticket",
                "type": "plain_text"
              },
              "placeholder": nil,
              "value": "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1628573950.001500\",\"trace_id\":null,\"query_text\":\" printer issues\"}",
              "actionTs": "1628574380.033307",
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
              "blockId": "jbv",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP",
        "scope": "GROUP"
      },
      "channel_type": "SLACK",
      "request_id": "37ad6944-b47e-4357-8aab-f805febb53b1",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end

  def params_with_ws(workspace_id)
    {
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "view": {
            "state": {
              "values": {
                "workspace_id": {
                  "{\"action_id\":\"FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM\",\"field_type\":\"static_select-action\"}": {
                    "type": "static_select",
                    "selectedOption": {
                      "text": {
                        "emoji": true,
                        "text": "IT",
                        "type": "plain_text"
                      },
                      "value": workspace_id
                    }
                  }
                },
                "{\"block_id\":\"numb_940003429\",\"vl\":\"1\"}": {
                  "plain_text_input-action": {
                    "selectedTime": nil,
                    "selectedConversation": nil,
                    "selectedChannel": nil,
                    "selectedOptions": nil,
                    "selectedUsers": nil,
                    "selectedChannels": nil,
                    "selectedUser": nil,
                    "type": "plain_text_input",
                    "selectedDate": nil,
                    "selectedConversations": nil,
                    "value": nil,
                    "selectedOption": nil
                  }
                }
              }
            }
          },
          "enterpriseInstall": false,
          "actions": [
            {
              "blockId": "workspace_id",
              "actionId": "{\"action_id\":\"FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM\",\"field_type\":\"static_select-action\"}"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK"
    }
  end

  def params_without_ws
    {
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "view": {
            "state": {
              "values": {
                "dropdown": {
                  "{\"action_id\":\"FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM\",\"field_type\":\"static_select-action\"}": {
                    "type": "static_select",
                    "selectedOption": {
                      "text": {
                        "emoji": true,
                        "text": "IT",
                        "type": "plain_text"
                      },
                      "value": "1"
                    }
                  }
                },
                "{\"block_id\":\"numb_940003429\",\"vl\":\"1\"}": {
                  "plain_text_input-action": {
                    "selectedTime": nil,
                    "selectedConversation": nil,
                    "selectedChannel": nil,
                    "selectedOptions": nil,
                    "selectedUsers": nil,
                    "selectedChannels": nil,
                    "selectedUser": nil,
                    "type": "plain_text_input",
                    "selectedDate": nil,
                    "selectedConversations": nil,
                    "value": nil,
                    "selectedOption": nil
                  }
                }
              }
            }
          },
          "enterpriseInstall": false,
          "actions": [
            {
              "blockId": "workspace_id",
              "actionId": "{\"action_id\":\"FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM\",\"field_type\":\"static_select-action\"}"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK"
    }
  end

  def conversation_parent_params
    { "actionee_user" => { "role" => 2, "user_id" => 7839866231326653000, "profile" => { "is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326653000, "name" => "Siva Kumar", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U02FGE54GMN" }, "external_user_id" => "7839866231326653294" }, "additional_data" => { "STATUS" => "200", "messages" => [{ "is_locked" => false, "client_msg_id" => "58e876d0-8d85-43b8-87d6-d32435470a57", "blocks" => [{ "elements" => [{ "elements" => [{ "user_id" => "U029KGUP7BL", "type" => "user" }, { "text" => " testing ticket history", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "SM2" }], "reply_users" => ["U029KGUP7BL", "U02FGE54GMN"], "team" => "T0294QW743Z", "type" => "message", "reply_count" => 29, "subscribed" => false, "thread_ts" => "1644300133.606279", "reply_users_count" => 2, "text" => "<@U029KGUP7BL> testing ticket history", "user" => "U02FGE54GMN", "ts" => "1644300133.606279", "latest_reply" => "1644301354.895899" }, { "client_msg_id" => "884793d7-4419-46d8-8f42-d95f4ab0ce9d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "nine", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "3CfY" }], "thread_ts" => "1644300133.606279", "text" => "nine", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300599.003789" }, { "client_msg_id" => "48bf9322-5750-4157-a831-6d73815a5a23", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "ten", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "/hLg/" }], "thread_ts" => "1644300133.606279", "text" => "ten", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301160.760219" }, { "client_msg_id" => "192b55a4-106d-4f55-8be8-8ad1d0f713c2", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "leven", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "3VX+" }], "thread_ts" => "1644300133.606279", "text" => "leven", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301162.645259" }, { "client_msg_id" => "0ab07901-1abe-4a5c-8a31-b66ffdb634af", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twelve", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "ELm" }], "thread_ts" => "1644300133.606279", "text" => "twelve", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301165.532259" }, { "client_msg_id" => "50552fdd-1cd3-4c97-bd7d-6ab6bc3b4eff", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "thirteen", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "lJV" }], "thread_ts" => "1644300133.606279", "text" => "thirteen", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301168.046269" }, { "client_msg_id" => "9772546d-53d3-4793-a048-744ebad6019c", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "14", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "eNPu" }], "thread_ts" => "1644300133.606279", "text" => "14", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301169.636689" }, { "client_msg_id" => "ce3310f4-2818-41c5-b9cd-948d5a7a4387", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "15", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "Kjxuo" }], "thread_ts" => "1644300133.606279", "text" => "15", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301171.005959" }, { "client_msg_id" => "65c9550d-d77d-4aed-bc37-b92f7b937b6e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "16", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9Iz" }], "thread_ts" => "1644300133.606279", "text" => "16", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301172.135259" }, { "client_msg_id" => "44d6f9f0-5fe4-473d-bb80-7acf62b4820e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "17", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "2YB=R" }], "thread_ts" => "1644300133.606279", "text" => "17", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301174.413149" }, { "client_msg_id" => "f9a6b4d4-8a5d-4b54-9a2b-b027c0464d7e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "eighteen", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "zit1" }], "thread_ts" => "1644300133.606279", "text" => "eighteen", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301177.990379" }, { "client_msg_id" => "5eb8864c-c8f9-4bd3-9ac9-a1b0bd686b9d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "19", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "a29" }], "thread_ts" => "1644300133.606279", "text" => "19", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301180.145569" }, { "client_msg_id" => "5a4b026d-5323-4de8-8e2d-cf92521f4087", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "20", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9aDr" }], "thread_ts" => "1644300133.606279", "text" => "20", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301181.926249" }, { "client_msg_id" => "ef44f6e6-f183-43ae-bd2f-53d8cb2aea47", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twentyone", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "r4eb" }], "thread_ts" => "1644300133.606279", "text" => "twentyone", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301185.009709" }, { "client_msg_id" => "1a92a63c-8278-43ca-b73e-6dc239b7a4b4", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twenty2", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "Hpjj" }], "thread_ts" => "1644300133.606279", "text" => "twenty2", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301189.211309" }, { "client_msg_id" => "9dcbee38-73dc-415d-9903-b4a84e17195a", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "23", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "FlH" }], "thread_ts" => "1644300133.606279", "text" => "23", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301345.051119" }, { "client_msg_id" => "025f2e26-ccb0-4440-80e5-90121ff412aa", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "24", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "=Tse1" }], "thread_ts" => "1644300133.606279", "text" => "24", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301346.453989" }, { "client_msg_id" => "a2b5d375-cc81-4581-9dca-d39329ab1e69", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "25", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9QfT" }], "thread_ts" => "1644300133.606279", "text" => "25", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301347.784669" }, { "client_msg_id" => "0ce819b3-7bf2-48ce-b4b6-34332f973191", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "26", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "eCD" }], "thread_ts" => "1644300133.606279", "text" => "26", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301350.770509" }, { "client_msg_id" => "66c907f2-96ba-49cd-b82c-20a64ef54db2", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "27", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "ilR" }], "thread_ts" => "1644300133.606279", "text" => "27", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301352.697489" }, { "client_msg_id" => "e5bcc10d-26bb-4ad6-ad6c-a59cb1623a43", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "28", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "0Uyq" }], "thread_ts" => "1644300133.606279", "text" => "28", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301354.895899" }], "response_metadata" => { "next_cursor" => "bmV4dF90czoxNjQ0MzAwNTk3NTY5MjE5" }, "has_more" => true, "ok" => true, "users" => [{ "role" => 2, "user_id" => 7839866231326643000, "profile" => { "is_oauth_done" => 0, "timezone" => "America/Los_Angeles", "bot" => true, "profile_id" => 7839866231326643000, "name" => "Servicebot Staging", "is_bot" => true, "profile_unique_id" => "U029KGUP7BL", "external_user_id" => "U029KGUP7BL" }, "external_user_id" => "7839866231326642824" }, { "role" => 2, "user_id" => 7839866231326653000, "profile" => { "is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326653000, "name" => "Siva Kumar", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U02FGE54GMN" }, "external_user_id" => "7839866231326653294" }] }, "app_users" => [{ "role" => 2, "user_id" => 7839866231326653000, "profile" => { "is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326653000, "name" => "Siva Kumar", "is_bot" => false, "profile_unique_id" => "shiv609@gmail.com", "external_user_id" => "U02FGE54GMN" }, "external_user_id" => "7839866231326653294" }], "client" => { "channel_unique_id" => "T0294QW743Z", "account_id" => 1, "account_domain" => "vachannel1.freshmrr.com", "account_cname" => "", "name" => "vachannel1", "owner_application_id" => 3, "application_id" => 15, "channel_id" => 7839866231326566000 }, "action_block" => { "payload_type" => "message_action", "payload" => { "enterprise" => nil, "triggerId" => "3165482431366.2310846242135.0b5cdb117f465a5475c64bac9d8f39f5", "channel" => { "name" => "lotr-demo", "id" => "C02AMGWTWVC" }, "team" => { "domain" => "vachannel1", "id" => "T0294QW743Z", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "message_action", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => 2, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => ["U029KGUP7BL", "U02FGE54GMN"], "type" => "message", "displayAsBot" => false, "lastRead" => "1644301354.895899", "subscribed" => true, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => "58e876d0-8d85-43b8-87d6-d32435470a57", "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => "1644301354.895899", "inviter" => nil, "text" => "<@U029KGUP7BL> testing ticket history", "botId" => nil, "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "SM2", "elements" => [{ "elements" => [{ "style" => nil, "type" => "user", "userId" => "U029KGUP7BL" }, { "style" => nil, "text" => " testing ticket history", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text" }], "parentUserId" => nil, "team" => "T0294QW743Z", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => 29, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => "1644300133.606279", "user" => "U02FGE54GMN", "username" => nil, "ts" => "1644300133.606279" }, "messageTs" => "1644300133.606279", "token" => "dummy", "responseUrl" => "https => //hooks.slack.com/app/T0294QW743Z/3184743941617/01A84Y7mXGXMqeF2H7Qy6UDJ", "callbackId" => "create_ticket_servicebot", "enterpriseInstall" => false, "user" => { "teamId" => "T0294QW743Z", "name" => "shiv609", "id" => "U02FGE54GMN" }, "actionTs" => "1646113636.804157" }, "action_id" => "create_ticket_servicebot", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "b954fa28-6017-441a-8671-e61d6ec3fef7", "version" => "channel", "id" => "slack" }.with_indifferent_access
  end

  def conversation_paginated_params
    { "actionee_user" => { "role" => 2, "user_id" => 7839866231326653000, "profile" => { "is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326653000, "name" => "Siva Kumar", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U02FGE54GMN" }, "external_user_id" => "7839866231326653294" }, "additional_data" => { "STATUS" => "200", "messages" => [{ "is_locked" => false, "client_msg_id" => "58e876d0-8d85-43b8-87d6-d32435470a57", "blocks" => [{ "elements" => [{ "elements" => [{ "user_id" => "U029KGUP7BL", "type" => "user" }, { "text" => " testing ticket history", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "SM2" }], "reply_users" => ["U029KGUP7BL", "U02FGE54GMN"], "team" => "T0294QW743Z", "type" => "message", "reply_count" => 29, "subscribed" => false, "thread_ts" => "1644300133.606279", "reply_users_count" => 2, "text" => "<@U029KGUP7BL> testing ticket history", "user" => "U02FGE54GMN", "ts" => "1644300133.606279", "latest_reply" => "1644301354.895899" }, { "bot_profile" => { "deleted" => false, "name" => "Servicebot Staging", "id" => "B029CQ7BV8E", "team_id" => "T0294QW743Z", "icons" => { "image_36" => "https => //avatars.slack-edge.com/2021-01-19/1650725600483_d03bc2358cb14b974746_36.png", "image_48" => "https => //avatars.slack-edge.com/2021-01-19/1650725600483_d03bc2358cb14b974746_48.png", "image_72" => "https => //avatars.slack-edge.com/2021-01-19/1650725600483_d03bc2358cb14b974746_72.png" }, "updated" => 1627558723, "app_id" => "A01JPL1QGSK" }, "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "text" => { "emoji" => true, "text" => "Sorry, I couldn't find anything. I'll let a human help you on this one.", "type" => "plain_text" }, "type" => "section", "block_id" => "hA=" }], "thread_ts" => "1644300133.606279", "text" => "Sorry, I couldn't find anything. I'll let a human help you on this one.", "team" => "T0294QW743Z", "type" => "message", "user" => "U029KGUP7BL", "bot_id" => "B029CQ7BV8E", "ts" => "1644300149.018399" }, { "client_msg_id" => "8141c6fd-270d-4678-b211-eaa513ae6522", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "vpn failure", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "wOO" }], "thread_ts" => "1644300133.606279", "text" => "vpn failure", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300171.751269" }, { "client_msg_id" => "374b86be-c26d-4f96-b62f-224907fdc0ac", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "hello and welcome", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "2B/" }], "thread_ts" => "1644300133.606279", "text" => "hello and welcome", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300577.508079" }, { "client_msg_id" => "a537e296-94ea-45e5-91a7-aa1bfb62210d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "test msg 4", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "U4h" }], "thread_ts" => "1644300133.606279", "text" => "test msg 4", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300580.668199" }, { "client_msg_id" => "a149457c-a3ae-4a2d-8f21-26b840ffb2e9", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "how it is working", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "Yg288" }], "thread_ts" => "1644300133.606279", "text" => "how it is working", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300584.827959" }, { "client_msg_id" => "7d88d54c-c6bd-420d-9d27-d7e249fac9ad", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "test msg 5", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "rsv=U" }], "thread_ts" => "1644300133.606279", "text" => "test msg 5", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300591.087629" }, { "client_msg_id" => "7ae40712-87d9-4a35-a0ee-e8fab1e85e93", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "six", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "XwpD" }], "thread_ts" => "1644300133.606279", "text" => "six", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300593.812829" }, { "client_msg_id" => "ad98edac-153b-4f2b-a89d-03319331f705", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "seve", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "ZBJ" }], "thread_ts" => "1644300133.606279", "text" => "seve", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300595.493199" }, { "client_msg_id" => "178beac0-20ba-4165-b87b-2e491c80c644", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "eight", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "uoPmo" }], "thread_ts" => "1644300133.606279", "text" => "eight", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300597.569219" }, { "client_msg_id" => "884793d7-4419-46d8-8f42-d95f4ab0ce9d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "nine", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "3CfY" }], "thread_ts" => "1644300133.606279", "text" => "nine", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300599.003789" }, { "client_msg_id" => "48bf9322-5750-4157-a831-6d73815a5a23", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "ten", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "/hLg/" }], "thread_ts" => "1644300133.606279", "text" => "ten", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301160.760219" }, { "client_msg_id" => "192b55a4-106d-4f55-8be8-8ad1d0f713c2", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "leven", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "3VX+" }], "thread_ts" => "1644300133.606279", "text" => "leven", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301162.645259" }, { "client_msg_id" => "0ab07901-1abe-4a5c-8a31-b66ffdb634af", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twelve", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "ELm" }], "thread_ts" => "1644300133.606279", "text" => "twelve", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301165.532259" }, { "client_msg_id" => "50552fdd-1cd3-4c97-bd7d-6ab6bc3b4eff", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "thirteen", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "lJV" }], "thread_ts" => "1644300133.606279", "text" => "thirteen", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301168.046269" }, { "client_msg_id" => "9772546d-53d3-4793-a048-744ebad6019c", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "14", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "eNPu" }], "thread_ts" => "1644300133.606279", "text" => "14", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301169.636689" }, { "client_msg_id" => "ce3310f4-2818-41c5-b9cd-948d5a7a4387", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "15", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "Kjxuo" }], "thread_ts" => "1644300133.606279", "text" => "15", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301171.005959" }, { "client_msg_id" => "65c9550d-d77d-4aed-bc37-b92f7b937b6e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "16", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9Iz" }], "thread_ts" => "1644300133.606279", "text" => "16", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301172.135259" }, { "client_msg_id" => "44d6f9f0-5fe4-473d-bb80-7acf62b4820e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "17", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "2YB=R" }], "thread_ts" => "1644300133.606279", "text" => "17", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301174.413149" }, { "client_msg_id" => "f9a6b4d4-8a5d-4b54-9a2b-b027c0464d7e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "eighteen", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "zit1" }], "thread_ts" => "1644300133.606279", "text" => "eighteen", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301177.990379" }, { "client_msg_id" => "5eb8864c-c8f9-4bd3-9ac9-a1b0bd686b9d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "19", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "a29" }], "thread_ts" => "1644300133.606279", "text" => "19", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301180.145569" }], "response_metadata" => { "next_cursor" => "bmV4dF90czoxNjQ0MzAxMTgxOTI2MjQ5" }, "has_more" => true, "ok" => true, "users" => [{ "role" => 2, "user_id" => 7839866231326643000, "profile" => { "is_oauth_done" => 0, "timezone" => "America/Los_Angeles", "bot" => true, "profile_id" => 7839866231326643000, "name" => "Servicebot Staging", "is_bot" => true, "profile_unique_id" => "U029KGUP7BL", "external_user_id" => "U029KGUP7BL" }, "external_user_id" => "7839866231326642824" }, { "role" => 2, "user_id" => 7839866231326653000, "profile" => { "is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326653000, "name" => "Siva Kumar", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U02FGE54GMN" }, "external_user_id" => "7839866231326653294" }] }, "app_users" => [{ "role" => 2, "user_id" => 7839866231326653000, "profile" => { "is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326653000, "name" => "Siva Kumar", "is_bot" => false, "profile_unique_id" => "shiv609@gmail.com", "external_user_id" => "U02FGE54GMN" }, "external_user_id" => "7839866231326653294" }], "client" => { "channel_unique_id" => "T0294QW743Z", "account_id" => 1, "account_domain" => "vachannel1.freshmrr.com", "account_cname" => "", "name" => "vachannel1", "owner_application_id" => 3, "application_id" => 15, "channel_id" => 7839866231326566167 }, "action_block" => { "payload_type" => "message_action", "payload" => { "enterprise" => nil, "triggerId" => "3208597985104.2310846242135.8113ecf71808476aa397106b4c981234", "channel" => { "name" => "lotr-demo", "id" => "C02AMGWTWVC" }, "team" => { "domain" => "vachannel1", "id" => "T0294QW743Z", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "message_action", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => "7ae40712-87d9-4a35-a0ee-e8fab1e85e93", "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "six", "botId" => nil, "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "XwpD", "elements" => [{ "elements" => [{ "style" => nil, "text" => "six", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text" }], "parentUserId" => "U02FGE54GMN", "team" => "T0294QW743Z", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => "1644300133.606279", "user" => "U02FGE54GMN", "username" => nil, "ts" => "1644300593.812829" }, "messageTs" => "1644300593.812829", "token" => "dummy", "responseUrl" => "https => //hooks.slack.com/app/T0294QW743Z/3187173877476/o9F8lZp6CmbEZ6do4GoLRPm3", "callbackId" => "create_ticket_servicebot", "enterpriseInstall" => false, "user" => { "teamId" => "T0294QW743Z", "name" => "shiv609", "id" => "U02FGE54GMN" }, "actionTs" => "1646285742.225037" }, "action_id" => "create_ticket_servicebot", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "ac3cf478-0b56-4537-8b52-b5fa745449e5", "version" => "channel", "id" => "slack" }.with_indifferent_access
  end

  def conversation_replies
    { "STATUS" => "SUCCESS", "messages" => [{ "is_locked" => false, "client_msg_id" => "58e876d0-8d85-43b8-87d6-d32435470a57", "blocks" => [{ "elements" => [{ "elements" => [{ "user_id" => "U029KGUP7BL", "type" => "user" }, { "text" => " testing ticket history", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "SM2" }], "reply_users" => ["U029KGUP7BL", "U02FGE54GMN"], "team" => "T0294QW743Z", "type" => "message", "reply_count" => 29, "subscribed" => false, "thread_ts" => "1644300133.606279", "reply_users_count" => 2, "text" => "<@U029KGUP7BL> testing ticket history", "user" => "U02FGE54GMN", "ts" => "1644300133.606279", "latest_reply" => "1644301354.895899" }, { "client_msg_id" => "7ae40712-87d9-4a35-a0ee-e8fab1e85e93", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "six", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "XwpD" }], "thread_ts" => "1644300133.606279", "text" => "six", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300593.812829" }, { "client_msg_id" => "ad98edac-153b-4f2b-a89d-03319331f705", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "seve", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "ZBJ" }], "thread_ts" => "1644300133.606279", "text" => "seve", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300595.493199" }, { "client_msg_id" => "178beac0-20ba-4165-b87b-2e491c80c644", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "eight", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "uoPmo" }], "thread_ts" => "1644300133.606279", "text" => "eight", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300597.569219" }, { "client_msg_id" => "884793d7-4419-46d8-8f42-d95f4ab0ce9d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "nine", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "3CfY" }], "thread_ts" => "1644300133.606279", "text" => "nine", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644300599.003789" }, { "client_msg_id" => "48bf9322-5750-4157-a831-6d73815a5a23", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "ten", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "/hLg/" }], "thread_ts" => "1644300133.606279", "text" => "ten", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301160.760219" }, { "client_msg_id" => "192b55a4-106d-4f55-8be8-8ad1d0f713c2", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "leven", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "3VX+" }], "thread_ts" => "1644300133.606279", "text" => "leven", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301162.645259" }, { "client_msg_id" => "0ab07901-1abe-4a5c-8a31-b66ffdb634af", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twelve", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "ELm" }], "thread_ts" => "1644300133.606279", "text" => "twelve", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301165.532259" }, { "client_msg_id" => "50552fdd-1cd3-4c97-bd7d-6ab6bc3b4eff", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "thirteen", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "lJV" }], "thread_ts" => "1644300133.606279", "text" => "thirteen", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301168.046269" }, { "client_msg_id" => "9772546d-53d3-4793-a048-744ebad6019c", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "14", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "eNPu" }], "thread_ts" => "1644300133.606279", "text" => "14", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301169.636689" }, { "client_msg_id" => "ce3310f4-2818-41c5-b9cd-948d5a7a4387", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "15", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "Kjxuo" }], "thread_ts" => "1644300133.606279", "text" => "15", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301171.005959" }, { "client_msg_id" => "65c9550d-d77d-4aed-bc37-b92f7b937b6e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "16", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9Iz" }], "thread_ts" => "1644300133.606279", "text" => "16", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301172.135259" }, { "client_msg_id" => "44d6f9f0-5fe4-473d-bb80-7acf62b4820e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "17", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "2YB=R" }], "thread_ts" => "1644300133.606279", "text" => "17", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301174.413149" }, { "client_msg_id" => "f9a6b4d4-8a5d-4b54-9a2b-b027c0464d7e", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "eighteen", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "zit1" }], "thread_ts" => "1644300133.606279", "text" => "eighteen", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301177.990379" }, { "client_msg_id" => "5eb8864c-c8f9-4bd3-9ac9-a1b0bd686b9d", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "19", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "a29" }], "thread_ts" => "1644300133.606279", "text" => "19", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301180.145569" }, { "client_msg_id" => "5a4b026d-5323-4de8-8e2d-cf92521f4087", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "20", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9aDr" }], "thread_ts" => "1644300133.606279", "text" => "20", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301181.926249" }, { "client_msg_id" => "ef44f6e6-f183-43ae-bd2f-53d8cb2aea47", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twentyone", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "r4eb" }], "thread_ts" => "1644300133.606279", "text" => "twentyone", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301185.009709" }, { "client_msg_id" => "1a92a63c-8278-43ca-b73e-6dc239b7a4b4", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "twenty2", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "Hpjj" }], "thread_ts" => "1644300133.606279", "text" => "twenty2", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301189.211309" }, { "client_msg_id" => "9dcbee38-73dc-415d-9903-b4a84e17195a", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "23", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "FlH" }], "thread_ts" => "1644300133.606279", "text" => "23", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301345.051119" }, { "client_msg_id" => "025f2e26-ccb0-4440-80e5-90121ff412aa", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "24", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "=Tse1" }], "thread_ts" => "1644300133.606279", "text" => "24", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301346.453989" }, { "client_msg_id" => "a2b5d375-cc81-4581-9dca-d39329ab1e69", "parent_user_id" => "U02FGE54GMN", "blocks" => [{ "elements" => [{ "elements" => [{ "text" => "25", "type" => "text" }], "type" => "rich_text_section" }], "type" => "rich_text", "block_id" => "9QfT" }], "thread_ts" => "1644300133.606279", "text" => "25", "team" => "T0294QW743Z", "type" => "message", "user" => "U02FGE54GMN", "ts" => "1644301347.784669" }], "response_metadata" => { "next_cursor" => "bmV4dF90czoxNjQ0MzAxMzUwNzcwNTA5" }, "has_more" => true, "ok" => true, "users" => [{ "external_user_id" => "7839866231326642824", "role" => 2, "profile" => { "name" => "Servicebot Staging", "timezone" => "America/Los_Angeles", "bot" => true, "profile_unique_id" => "U029KGUP7BL", "profile_id" => 7839866231326642744, "external_user_id" => "U029KGUP7BL", "is_bot" => true, "is_oauth_done" => 0 }, "user_id" => 7839866231326642824 }, { "external_user_id" => "7839866231326653294", "role" => 2, "profile" => { "name" => "Siva Kumar", "timezone" => "Asia/Kolkata", "bot" => false, "profile_unique_id" => "shiv609@gmail.com", "profile_id" => 7839866231326653214, "external_user_id" => "U02FGE54GMN", "is_bot" => false, "is_oauth_done" => 0 }, "user_id" => 7839866231326653294 }] }.with_indifferent_access
  end

  def channel_link
    'https://vachannel1.slack.com/archives/C02AMGWTWVC/p1644300133606279?thread_ts=1644300133.606279&cid=C02AMGWTWVC'
  end

  def link_params
    { "external_group_id" => "C02AMGWTWVC", "channel_id" => 7839866231326566085, "ts" => "1644300133.606279" }.with_indifferent_access
  end

  def response
    { "STATUS" => "SUCCESS", "channel" => "C02AMGWTWVC", "ok" => true, "permalink" => "https://vachannel1.slack.com/archives/C02AMGWTWVC/p1644300133606279?thread_ts=1644300133.606279&cid=C02AMGWTWVC" }
  end

  # rubocop:enable Cop/CopDisableFinder, Style/WordArray

  before(:each) do
    @agent.make_current
    slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
    allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
  end

  context 'when form have complex fields or count of fields is greater than 12 fields' do
    it 'returns complex form for inc ticket in slack for agents' do
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params).call.keys).to match_array(%w(blocks close private_metadata title type))
    end

    it 'returns complex form for inc ticket in slack for requesters' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params).call.keys).to match_array(%w(blocks close private_metadata title type))
    end

    it 'returns parent ticket history complex form for inc ticket in slack' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{link_params[:channel_id]}/get-permalink"
      stub_request(:get, query_url).to_return(body: response.to_json, status: 200)
      allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T0294QW743Z').and_return(true)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: conversation_parent_params).call.keys).to match_array(%w(blocks close private_metadata title type))
    end

    it 'returns paginated ticket history complex form for inc ticket in slack' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::Slack::ChannelLink).to receive(:slack_permalink).and_return(channel_link)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Conversation::PaginatedChildThread).to receive(:conversation_replies).and_return(conversation_replies)
      allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T0294QW743Z').and_return(true)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: conversation_paginated_params).call.keys).to match_array(%w(blocks close private_metadata title type))
    end
  end

  context 'when account in multi workspace mode and and default workspace visibility is true' do
    it 'returns template params with workspace field' do
      @agent.make_current
      @account.ticket_fields.find_by(name: 'workspace_id')&.destroy
      @account.clear_ticket_fields_from_cache
      ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([2, 3])
      complex_view_obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params)
      expect(complex_view_obj.send(:template_params).dig(:workspace_field)).to eq(ticket_fields)
    ensure
      ticket_fields.destroy
    end
  end

  context 'when account in multi workspace mode and and default workspace visibility is false' do
    it 'return template params without workspace field' do
      add_new_user(@account).make_current
      @account.clear_ticket_fields_from_cache
      ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: false)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      complex_view_obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params)
      expect(complex_view_obj.send(:template_params).dig(:workspace_field)).to be_nil
    ensure
      ticket_fields.destroy
    end
  end

  context 'when account in multi workspace mode and and default workspace visibility is false' do
    it 'return template params without workspace field' do
      @account.clear_ticket_fields_from_cache
      ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: false)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      complex_view_obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params)
      expect(complex_view_obj.send(:template_params).dig(:workspace_field)).to be_nil
    ensure
      ticket_fields.destroy
    end
  end

  context 'when payload contains workspace_id and support_v2? is enabled' do
    context 'when workspace is in active state' do
      it 'returns url params with workspace_id equal to workspace_id' do
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        workspace = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, name: 'IT' }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        complex_view = ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params_with_ws(workspace.display_id))
        expect(complex_view.send(:url_params)[:workspace_id]).to eq(workspace.display_id)
      end
    end

    context 'when workspace is in draft state' do
      it 'returns url params without workspace_id' do
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        workspace = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, name: 'IT', state: Workspace::WORKSPACE_STATE[:draft] }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        complex_view = ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params_with_ws(workspace.display_id))
        expect(complex_view.send(:url_params)[:workspace_id]).to be nil
      end
    end

    context 'when workspace field is not present in the payload' do
      it 'returns url params without workspace_id' do
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, name: 'IT', state: Workspace::WORKSPACE_STATE[:draft] }).make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        complex_view = ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView.new(params: params_without_ws)
        expect(complex_view.send(:url_params)[:workspace_id]).to be nil
      end
    end
  end
end
