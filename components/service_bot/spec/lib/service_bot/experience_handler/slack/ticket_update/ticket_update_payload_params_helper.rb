# frozen_string_literal: true
module TicketUpdatePayloadParamsHelper
  def open_update_form_params(options = {})
    {
      "app_users": [
        {
          "role": 1,
          "user_id": User.current.id,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231327257000,
            "name": "shireesha.kallamadi",
            "is_bot": false,
            "profile_unique_id": User.current.email,
            "external_user_id": "U047G5TA7V3"
          },
          "external_user_id": "7839866231327256738"
        }
      ],
      "client": {
        "channel_unique_id": "T0474HPKKBR",
        "account_id": Account.current.id,
        "account_domain": "share-shireesha.freshttl.com",
        "account_cname": "",
        "org_id": 480363060127552960,
        "name": "share",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326597000
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": false,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1666939989.075599",
            "app_unfurl": false,
            "channelId": "D047G62EM0D"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "4289230687954.4242601665399.518384656962f02083a3d28b08037a22",
          "channel": {
            "name": "directmessage",
            "id": "D047G62EM0D"
          },
          "team": {
            "domain": "share-lf88506",
            "id": "T0474HPKKBR",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "block_actions",
          "message": {
            "itemType": nil,
            "attachments": [
              {
                "metadata": nil,
                "footerIcon": nil,
                "appUnfurl": nil,
                "id": 1,
                "text": "This website is for sale! <http://freshservice-dev.com|freshservice-dev.com> is your first and best source for all of the information you’re looking for. From general topics to more of what you would expect to find here, <http://freshservice-dev.com|freshservice-dev.com> has it all. We hope you find what you are searching for!",
                "imageWidth": nil,
                "videoHtmlWidth": nil,
                "thumbWidth": nil,
                "videoHtml": nil,
                "mrkdwnIn": nil,
                "replyUnfurl": nil,
                "filename": nil,
                "size": nil,
                "authorName": nil,
                "files": nil,
                "msgSubtype": nil,
                "imageBytes": nil,
                "fields": nil,
                "fallback": "freshservice-dev.com - This website is for sale! - freshservice dev Resources and Information.",
                "actions": nil,
                "thumbHeight": nil,
                "color": nil,
                "serviceIcon": "http://img.sedoparking.com/templates/logos/sedo_logo.png",
                "indent": nil,
                "footer": nil,
                "threadRootUnfurl": nil,
                "serviceUrl": nil,
                "title": "freshservice-dev.com - This website is for sale! - freshservice dev Resources and Information.",
                "pretext": nil,
                "imageUrl": nil,
                "appUnfurlUrl": nil,
                "authorLink": nil,
                "authorIcon": nil,
                "botId": nil,
                "thumbUrl": nil,
                "videoHtmlHeight": nil,
                "titleLink": "https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*",
                "channelId": nil,
                "authorSubname": nil,
                "blocks": nil,
                "originalUrl": "https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*",
                "serviceName": "ww16.localhost.freshservice-dev.com",
                "authorId": nil,
                "imageHeight": nil,
                "url": nil,
                "callbackId": nil,
                "msgUnfurl": nil,
                "fromUrl": "https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*",
                "channelName": nil,
                "mimetype": nil,
                "ts": nil
              }
            ],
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
            "botId": "B047K4QJXT4",
            "locked": false,
            "wibblr": false,
            "unfurlMedia": false,
            "item": nil,
            "edited": nil,
            "blocks": [
              {
                "blockId": "JtbXE",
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
                "blockId": "iVw",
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
                "blockId": "D0H",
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
                "blockId": "/pcUT",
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
                "blockId": "2aayB",
                "elements": [
                  {
                    "confirm": nil,
                    "actionId": "FS_SERVICE_BOT_TICKET_UPDATE_MODAL_IN_DM",
                    "style": "primary",
                    "text": {
                      "emoji": true,
                      "text": "Update",
                      "type": "plain_text"
                    },
                    "type": "button",
                    "value": "{\"ticket_id\":#{options[:ticket].display_id}}",
                    "url": nil
                  }
                ],
                "type": "actions"
              }
            ],
            "parentUserId": nil,
            "team": "T0474HPKKBR",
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
            "user": "U047K2CDLHH",
            "username": nil,
            "ts": "1666939989.075599"
          },
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T0474HPKKBR/4291693162500/RRNh8XiBC3CTpfyFXi2QiqCl",
          "view": nil,
          "enterpriseInstall": false,
          "state": {
            "values": {}
          },
          "user": {
            "teamId": "T0474HPKKBR",
            "name": "shireesha.kallamadi",
            "id": "U047G5TA7V3",
            "username": "shireesha.kallamadi"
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
                "text": "Update",
                "type": "plain_text"
              },
              "placeholder": nil,
              "value": "{\"ticket_id\":#{options[:ticket].display_id}}",
              "actionTs": "1666940022.050130",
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
              "blockId": "2aayB",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": "FS_SERVICE_BOT_TICKET_UPDATE_MODAL_IN_DM"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_TICKET_UPDATE_MODAL_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "f05146f3-49eb-49de-b37a-3c86995ef50c",
      "version": "channel",
      "format": "json",
      "controller": "channel/service_bot/experience",
      "action": "create",
      "id": "slack",
      "experience": {
        "app_users": [
          {
            "role": 1,
            "user_id": User.current.id,
            "profile": {
              "is_oauth_done": 1,
              "timezone": "Asia/Kolkata",
              "bot": false,
              "profile_id": 7839866231327257000,
              "name": "shireesha.kallamadi",
              "is_bot": false,
              "profile_unique_id": User.current.email,
              "external_user_id": "U047G5TA7V3"
            },
            "external_user_id": "7839866231327256738"
          }
        ],
        "client": {
          "channel_unique_id": "T0474HPKKBR",
          "account_id": Account.current.id,
          "account_domain": "share-shireesha.freshttl.com",
          "account_cname": "",
          "org_id": 480363060127552960,
          "name": "share",
          "owner_application_id": 3,
          "application_id": 15,
          "channel_id": 7839866231326597000
        },
        "action_block": {
          "payload_type": "block_actions",
          "payload": {
            "container": {
              "ephemeral": false,
              "attachmentId": nil,
              "text": nil,
              "type": "message",
              "messageTs": "1666939989.075599",
              "app_unfurl": false,
              "channelId": "D047G62EM0D"
            },
            "apiAppId": "A01JPL1QGSK",
            "enterprise": nil,
            "triggerId": "4289230687954.4242601665399.518384656962f02083a3d28b08037a22",
            "channel": {
              "name": "directmessage",
              "id": "D047G62EM0D"
            },
            "team": {
              "domain": "share-lf88506",
              "id": "T0474HPKKBR",
              "enterpriseId": nil,
              "enterpriseName": nil
            },
            "type": "block_actions",
            "message": {
              "itemType": nil,
              "attachments": [
                {
                  "metadata": nil,
                  "footerIcon": nil,
                  "appUnfurl": nil,
                  "id": 1,
                  "text": "This website is for sale! <http://freshservice-dev.com|freshservice-dev.com> is your first and best source for all of the information you’re looking for. From general topics to more of what you would expect to find here, <http://freshservice-dev.com|freshservice-dev.com> has it all. We hope you find what you are searching for!",
                  "imageWidth": nil,
                  "videoHtmlWidth": nil,
                  "thumbWidth": nil,
                  "videoHtml": nil,
                  "mrkdwnIn": nil,
                  "replyUnfurl": nil,
                  "filename": nil,
                  "size": nil,
                  "authorName": nil,
                  "files": nil,
                  "msgSubtype": nil,
                  "imageBytes": nil,
                  "fields": nil,
                  "fallback": "freshservice-dev.com - This website is for sale! - freshservice dev Resources and Information.",
                  "actions": nil,
                  "thumbHeight": nil,
                  "color": nil,
                  "serviceIcon": "http://img.sedoparking.com/templates/logos/sedo_logo.png",
                  "indent": nil,
                  "footer": nil,
                  "threadRootUnfurl": nil,
                  "serviceUrl": nil,
                  "title": "freshservice-dev.com - This website is for sale! - freshservice dev Resources and Information.",
                  "pretext": nil,
                  "imageUrl": nil,
                  "appUnfurlUrl": nil,
                  "authorLink": nil,
                  "authorIcon": nil,
                  "botId": nil,
                  "thumbUrl": nil,
                  "videoHtmlHeight": nil,
                  "titleLink": "https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*",
                  "channelId": nil,
                  "authorSubname": nil,
                  "blocks": nil,
                  "originalUrl": "https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*",
                  "serviceName": "ww16.localhost.freshservice-dev.com",
                  "authorId": nil,
                  "imageHeight": nil,
                  "url": nil,
                  "callbackId": nil,
                  "msgUnfurl": nil,
                  "fromUrl": "https://localhost.freshservice-dev.com/support/tickets/49%7C*[INC-49]*",
                  "channelName": nil,
                  "mimetype": nil,
                  "ts": nil
                }
              ],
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
              "botId": "B047K4QJXT4",
              "locked": false,
              "wibblr": false,
              "unfurlMedia": false,
              "item": nil,
              "edited": nil,
              "blocks": [
                {
                  "blockId": "JtbXE",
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
                  "blockId": "iVw",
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
                  "blockId": "D0H",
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
                  "blockId": "/pcUT",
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
                  "blockId": "2aayB",
                  "elements": [
                    {
                      "confirm": nil,
                      "actionId": "FS_SERVICE_BOT_TICKET_UPDATE_MODAL_IN_DM",
                      "style": "primary",
                      "text": {
                        "emoji": true,
                        "text": "Update",
                        "type": "plain_text"
                      },
                      "type": "button",
                      "value": "{\"ticket_id\":#{options[:ticket].display_id}}",
                      "url": nil
                    }
                  ],
                  "type": "actions"
                }
              ],
              "parentUserId": nil,
              "team": "T0474HPKKBR",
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
              "user": "U047K2CDLHH",
              "username": nil,
              "ts": "1666939989.075599"
            },
            "token": "dummy",
            "responseUrl": "https://hooks.slack.com/actions/T0474HPKKBR/4291693162500/RRNh8XiBC3CTpfyFXi2QiqCl",
            "view": nil,
            "enterpriseInstall": false,
            "state": {
              "values": {}
            },
            "user": {
              "teamId": "T0474HPKKBR",
              "name": "shireesha.kallamadi",
              "id": "U047G5TA7V3",
              "username": "shireesha.kallamadi"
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
                  "text": "Update",
                  "type": "plain_text"
                },
                "placeholder": nil,
                "value": "{\"ticket_id\":#{options[:ticket].display_id}}",
                "actionTs": "1666940022.050130",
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
                "blockId": "2aayB",
                "confirm": nil,
                "initialTime": nil,
                "initialChannels": nil,
                "initialOptions": nil,
                "actionId": "FS_SERVICE_BOT_TICKET_UPDATE_MODAL_IN_DM"
              }
            ]
          },
          "action_id": "FS_SERVICE_BOT_TICKET_UPDATE_MODAL_IN_DM",
          "scope": "DM"
        },
        "channel_type": "SLACK",
        "request_id": "f05146f3-49eb-49de-b37a-3c86995ef50c"
      }
    }.with_indifferent_access
  end

  def updated_ticket_form_params(options = {})
    {
      "app_users": [
        {
          "role": 1,
          "user_id": User.current.id,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231327257000,
            "name": "shireesha.kallamadi",
            "is_bot": false,
            "profile_unique_id": User.current.email,
            "external_user_id": "U047G5TA7V3"
          },
          "external_user_id": "7839866231327256738"
        }
      ],
      "client": {
        "channel_unique_id": "T0474HPKKBR",
        "account_id": Account.current.id,
        "account_domain": "share-shireesha.freshttl.com",
        "account_cname": "",
        "org_id": 480363060127552960,
        "name": "share",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326597000
      },
      "action_block": {
        "payload_type": "view_submission",
        "payload": {
          "view": {
            "submit": {
              "emoji": true,
              "text": "Submit",
              "type": "plain_text"
            },
            "blocks": [
              {
                "blockId": "TcW",
                "text": {
                  "text": "*Subject* \n What’s wrong with my email?\n\n*Description* \nHi Team, I have been unable to send any emails since this morning. What’s going on? Regards, Andrea\n\n ",
                  "type": "mrkdwn",
                  "verbatim": false
                },
                "type": "section",
                "fields": nil,
                "accessory": nil
              },
              {
                "blockId": "status",
                "dispatchAction": false,
                "hint": nil,
                "optional": false,
                "label": {
                  "emoji": true,
                  "text": "Status",
                  "type": "plain_text"
                },
                "type": "input",
                "element": {
                  "confirm": nil,
                  "initialOption": nil,
                  "options": [
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Open",
                        "type": "plain_text"
                      },
                      "value": "0",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Pending",
                        "type": "plain_text"
                      },
                      "value": "1",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Resolved",
                        "type": "plain_text"
                      },
                      "value": "2",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Closed",
                        "type": "plain_text"
                      },
                      "value": "3",
                      "url": nil
                    }
                  ],
                  "actionId": "static_select-action",
                  "optionGroups": nil,
                  "placeholder": {
                    "emoji": true,
                    "text": "Select an item",
                    "type": "plain_text"
                  },
                  "type": "static_select"
                }
              },
              {
                "blockId": "priority",
                "dispatchAction": false,
                "hint": nil,
                "optional": false,
                "label": {
                  "emoji": true,
                  "text": "Priority",
                  "type": "plain_text"
                },
                "type": "input",
                "element": {
                  "confirm": nil,
                  "initialOption": nil,
                  "options": [
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Low",
                        "type": "plain_text"
                      },
                      "value": "0",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Medium",
                        "type": "plain_text"
                      },
                      "value": "1",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "High",
                        "type": "plain_text"
                      },
                      "value": "2",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Urgent",
                        "type": "plain_text"
                      },
                      "value": "3",
                      "url": nil
                    }
                  ],
                  "actionId": "static_select-action",
                  "optionGroups": nil,
                  "placeholder": {
                    "emoji": true,
                    "text": "Select an item",
                    "type": "plain_text"
                  },
                  "type": "static_select"
                }
              }
            ],
            "externalId": "",
            "privateMetadata": "{\"ticket_id\":#{options[:ticket].display_id}}",
            "type": "modal",
            "title": {
              "emoji": true,
              "text": "Update properties",
              "type": "plain_text"
            },
            "clearOnClose": false,
            "previousViewId": nil,
            "appInstalledTeamId": "T0474HPKKBR",
            "rootViewId": "V048324LXGF",
            "submitDisabled": nil,
            "callbackId": "FS_SERVICE_BOT_TICKET_UPDATE_ACTION_IN_DM",
            "teamId": "T0474HPKKBR",
            "appId": "A01JPL1QGSK",
            "notifyOnClose": false,
            "id": "V048324LXGF",
            "state": {
              "values": {
                "priority": {
                  "static_select-action": {
                    "selectedTime": nil,
                    "selectedConversation": nil,
                    "selectedChannel": nil,
                    "selectedOptions": nil,
                    "selectedUsers": nil,
                    "selectedChannels": nil,
                    "selectedUser": nil,
                    "type": "static_select",
                    "selectedDate": nil,
                    "selectedConversations": nil,
                    "value": nil,
                    "selectedOption": {
                      "text": {
                        "emoji": true,
                        "text": "Urgent",
                        "type": "plain_text"
                      },
                      "value": "3"
                    }
                  }
                },
                "status": {
                  "static_select-action": {
                    "selectedTime": nil,
                    "selectedConversation": nil,
                    "selectedChannel": nil,
                    "selectedOptions": nil,
                    "selectedUsers": nil,
                    "selectedChannels": nil,
                    "selectedUser": nil,
                    "type": "static_select",
                    "selectedDate": nil,
                    "selectedConversations": nil,
                    "value": nil,
                    "selectedOption": {
                      "text": {
                        "emoji": true,
                        "text": options[:status_value],
                        "type": "plain_text"
                      },
                      "value": "3"
                    }
                  }
                }
              }
            },
            "botId": "B047K4QJXT4",
            "close": {
              "emoji": true,
              "text": "Cancel",
              "type": "plain_text"
            },
            "hash": "1666945463.PB9NWkp5"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "4292083267892.4242601665399.79d488b0398f26d474a22898647169e8",
          "enterpriseInstall": false,
          "team": {
            "domain": "share-lf88506",
            "id": "T0474HPKKBR",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "view_submission",
          "responseUrls": nil,
          "user": {
            "teamId": "T0474HPKKBR",
            "name": "shireesha.kallamadi",
            "id": "U047G5TA7V3",
            "username": "shireesha.kallamadi"
          },
          "cleared": false,
          "token": "dummy"
        },
        "action_id": "FS_SERVICE_BOT_TICKET_UPDATE_ACTION_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "7a962a5d-23b6-427f-8ee7-63f7659e03c9",
      "version": "channel",
      "format": "json",
      "controller": "channel/service_bot/experience",
      "action": "create",
      "id": "slack",
      "experience": {
        "app_users": [
          {
            "role": 1,
            "user_id": User.current.id,
            "profile": {
              "is_oauth_done": 1,
              "timezone": "Asia/Kolkata",
              "bot": false,
              "profile_id": 7839866231327257000,
              "name": "shireesha.kallamadi",
              "is_bot": false,
              "profile_unique_id": User.current.email,
              "external_user_id": "U047G5TA7V3"
            },
            "external_user_id": "7839866231327256738"
          }
        ],
        "client": {
          "channel_unique_id": "T0474HPKKBR",
          "account_id": Account.current.id,
          "account_domain": "share-shireesha.freshttl.com",
          "account_cname": "",
          "org_id": 480363060127552960,
          "name": "share",
          "owner_application_id": 3,
          "application_id": 15,
          "channel_id": 7839866231326597000
        },
        "action_block": {
          "payload_type": "view_submission",
          "payload": {
            "view": {
              "submit": {
                "emoji": true,
                "text": "Submit",
                "type": "plain_text"
              },
              "blocks": [
                {
                  "blockId": "TcW",
                  "text": {
                    "text": "*Subject* \n What’s wrong with my email?\n\n*Description* \nHi Team, I have been unable to send any emails since this morning. What’s going on? Regards, Andrea\n\n ",
                    "type": "mrkdwn",
                    "verbatim": false
                  },
                  "type": "section",
                  "fields": nil,
                  "accessory": nil
                },
                {
                  "blockId": "status",
                  "dispatchAction": false,
                  "hint": nil,
                  "optional": false,
                  "label": {
                    "emoji": true,
                    "text": "Status",
                    "type": "plain_text"
                  },
                  "type": "input",
                  "element": {
                    "confirm": nil,
                    "initialOption": nil,
                    "options": [
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Open",
                          "type": "plain_text"
                        },
                        "value": "0",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Pending",
                          "type": "plain_text"
                        },
                        "value": "1",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Resolved",
                          "type": "plain_text"
                        },
                        "value": "2",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Closed",
                          "type": "plain_text"
                        },
                        "value": "3",
                        "url": nil
                      }
                    ],
                    "actionId": "static_select-action",
                    "optionGroups": nil,
                    "placeholder": {
                      "emoji": true,
                      "text": "Select an item",
                      "type": "plain_text"
                    },
                    "type": "static_select"
                  }
                },
                {
                  "blockId": "priority",
                  "dispatchAction": false,
                  "hint": nil,
                  "optional": false,
                  "label": {
                    "emoji": true,
                    "text": "Priority",
                    "type": "plain_text"
                  },
                  "type": "input",
                  "element": {
                    "confirm": nil,
                    "initialOption": nil,
                    "options": [
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Low",
                          "type": "plain_text"
                        },
                        "value": "0",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Medium",
                          "type": "plain_text"
                        },
                        "value": "1",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "High",
                          "type": "plain_text"
                        },
                        "value": "2",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Urgent",
                          "type": "plain_text"
                        },
                        "value": "3",
                        "url": nil
                      }
                    ],
                    "actionId": "static_select-action",
                    "optionGroups": nil,
                    "placeholder": {
                      "emoji": true,
                      "text": "Select an item",
                      "type": "plain_text"
                    },
                    "type": "static_select"
                  }
                }
              ],
              "externalId": "",
              "privateMetadata": "{\"ticket_id\":#{options[:ticket].display_id}}",
              "type": "modal",
              "title": {
                "emoji": true,
                "text": "Update properties",
                "type": "plain_text"
              },
              "clearOnClose": false,
              "previousViewId": nil,
              "appInstalledTeamId": "T0474HPKKBR",
              "rootViewId": "V048324LXGF",
              "submitDisabled": nil,
              "callbackId": "FS_SERVICE_BOT_TICKET_UPDATE_ACTION_IN_DM",
              "teamId": "T0474HPKKBR",
              "appId": "A01JPL1QGSK",
              "notifyOnClose": false,
              "id": "V048324LXGF",
              "state": {
                "values": {
                  "priority": {
                    "static_select-action": {
                      "selectedTime": nil,
                      "selectedConversation": nil,
                      "selectedChannel": nil,
                      "selectedOptions": nil,
                      "selectedUsers": nil,
                      "selectedChannels": nil,
                      "selectedUser": nil,
                      "type": "static_select",
                      "selectedDate": nil,
                      "selectedConversations": nil,
                      "value": nil,
                      "selectedOption": {
                        "text": {
                          "emoji": true,
                          "text": options[:priority_value],
                          "type": "plain_text"
                        },
                        "value": "3"
                      }
                    }
                  },
                  "status": {
                    "static_select-action": {
                      "selectedTime": nil,
                      "selectedConversation": nil,
                      "selectedChannel": nil,
                      "selectedOptions": nil,
                      "selectedUsers": nil,
                      "selectedChannels": nil,
                      "selectedUser": nil,
                      "type": "static_select",
                      "selectedDate": nil,
                      "selectedConversations": nil,
                      "value": nil,
                      "selectedOption": {
                        "text": {
                          "emoji": true,
                          "text": "Closed",
                          "type": "plain_text"
                        },
                        "value": "3"
                      }
                    }
                  }
                }
              },
              "botId": "B047K4QJXT4",
              "close": {
                "emoji": true,
                "text": "Cancel",
                "type": "plain_text"
              },
              "hash": "1666945463.PB9NWkp5"
            },
            "apiAppId": "A01JPL1QGSK",
            "enterprise": nil,
            "triggerId": "4292083267892.4242601665399.79d488b0398f26d474a22898647169e8",
            "enterpriseInstall": false,
            "team": {
              "domain": "share-lf88506",
              "id": "T0474HPKKBR",
              "enterpriseId": nil,
              "enterpriseName": nil
            },
            "type": "view_submission",
            "responseUrls": nil,
            "user": {
              "teamId": "T0474HPKKBR",
              "name": "shireesha.kallamadi",
              "id": "U047G5TA7V3",
              "username": "shireesha.kallamadi"
            },
            "cleared": false,
            "token": "dummy"
          },
          "action_id": "FS_SERVICE_BOT_TICKET_UPDATE_ACTION_IN_DM",
          "scope": "DM"
        },
        "channel_type": "SLACK",
        "request_id": "7a962a5d-23b6-427f-8ee7-63f7659e03c9"
      }
    }.with_indifferent_access
  end
end
