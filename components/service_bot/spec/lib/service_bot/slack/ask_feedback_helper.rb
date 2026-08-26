# frozen_string_literal: true
module AskFeedbackHelper
  def create_ticket_payload
    {
      "app_users": [
        {
          "role": 2,
          "user_id": 7839866231327236000,
          "profile": {
            "is_oauth_done": 0,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231327236000,
            "name": "rehaan.haider",
            "is_bot": false,
            "profile_unique_id": @agent.email,
            "external_user_id": "U03PW6G4UAF"
          },
          "external_user_id": "7839866231327236008"
        }
      ],
      "client": {
        "channel_unique_id": "T03PPKTAC14",
        "account_id": 1,
        "account_domain": "srh.freshttl.com",
        "account_cname": "",
        "org_id": 460372376810632640,
        "name": "srh sample",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326594000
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
                "blockId": "requester",
                "dispatchAction": false,
                "hint": nil,
                "optional": false,
                "label": {
                  "emoji": true,
                  "text": "Search a requester",
                  "type": "plain_text"
                },
                "type": "input",
                "element": {
                  "multiline": false,
                  "minLength": nil,
                  "actionId": "plain_text_input-action",
                  "placeholder": nil,
                  "type": "plain_text_input",
                  "initialValue": @agent.email,
                  "maxLength": nil,
                  "dispatchActionConfig": {
                    "triggerActionsOn": [
                      "on_enter_pressed"
                    ]
                  }
                }
              },
              {
                "blockId": "subject",
                "dispatchAction": false,
                "hint": nil,
                "optional": false,
                "label": {
                  "emoji": true,
                  "text": "Subject",
                  "type": "plain_text"
                },
                "type": "input",
                "element": {
                  "multiline": false,
                  "minLength": nil,
                  "actionId": "plain_text_input-action",
                  "placeholder": nil,
                  "type": "plain_text_input",
                  "initialValue": nil,
                  "maxLength": nil,
                  "dispatchActionConfig": {
                    "triggerActionsOn": [
                      "on_enter_pressed"
                    ]
                  }
                }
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
                  "initialOption": {
                    "description": nil,
                    "text": {
                      "emoji": true,
                      "text": "Open",
                      "type": "plain_text"
                    },
                    "value": "2",
                    "url": nil
                  },
                  "options": [
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Open",
                        "type": "plain_text"
                      },
                      "value": "2",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Pending",
                        "type": "plain_text"
                      },
                      "value": "3",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Resolved",
                        "type": "plain_text"
                      },
                      "value": "4",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Closed",
                        "type": "plain_text"
                      },
                      "value": "5",
                      "url": nil
                    }
                  ],
                  "actionId": "static_select-action",
                  "optionGroups": nil,
                  "placeholder": {
                    "emoji": true,
                    "text": "Pick an option",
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
                  "initialOption": {
                    "description": nil,
                    "text": {
                      "emoji": true,
                      "text": "Low",
                      "type": "plain_text"
                    },
                    "value": "1",
                    "url": nil
                  },
                  "options": [
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Low",
                        "type": "plain_text"
                      },
                      "value": "1",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Medium",
                        "type": "plain_text"
                      },
                      "value": "2",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "High",
                        "type": "plain_text"
                      },
                      "value": "3",
                      "url": nil
                    },
                    {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Urgent",
                        "type": "plain_text"
                      },
                      "value": "4",
                      "url": nil
                    }
                  ],
                  "actionId": "static_select-action",
                  "optionGroups": nil,
                  "placeholder": {
                    "emoji": true,
                    "text": "Pick an option",
                    "type": "plain_text"
                  },
                  "type": "static_select"
                }
              },
              {
                "blockId": "description",
                "dispatchAction": false,
                "hint": nil,
                "optional": false,
                "label": {
                  "emoji": true,
                  "text": "Description",
                  "type": "plain_text"
                },
                "type": "input",
                "element": {
                  "multiline": true,
                  "minLength": nil,
                  "actionId": "plain_text_input-action",
                  "placeholder": nil,
                  "type": "plain_text_input",
                  "initialValue": "laptop",
                  "maxLength": nil,
                  "dispatchActionConfig": {
                    "triggerActionsOn": [
                      "on_enter_pressed"
                    ]
                  }
                }
              }
            ],
            "externalId": "",
            "privateMetadata": "{\"group_id\":123,\"parent_thread_id\":123,\"trace_id\":\"f53b8c90-30d4-47d8-a2fc-fb369a040234\",\"response_url\":\"https://hooks.slack.com/actions/T03PPKTAC14/3908276482643/bI02BUAmDybKBf3QHnHWgm1x\",\"is_helpful\":false,\"ts\":123,\"channel_id\":7839866231326593607,\"is_conversation\":false,\"external_group_id\":\"D03PW9EAAKC\",\"ask_feedback\":true}",
            "type": "modal",
            "title": {
              "emoji": true,
              "text": "Raise a Ticket",
              "type": "plain_text"
            },
            "clearOnClose": false,
            "previousViewId": nil,
            "appInstalledTeamId": "T03PPKTAC14",
            "rootViewId": "V03T301M6RF",
            "submitDisabled": nil,
            "callbackId": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM",
            "teamId": "T03PPKTAC14",
            "appId": "A01JPL1QGSK",
            "notifyOnClose": false,
            "id": "V03T301M6RF",
            "state": {
              "values": {
                "requester": {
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
                    "value": @agent.email,
                    "selectedOption": nil
                  }
                },
                "subject": {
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
                    "value": "aaasss",
                    "selectedOption": nil
                  }
                },
                "description": {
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
                    "value": "laptop",
                    "selectedOption": nil
                  }
                },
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
                        "text": "Low",
                        "type": "plain_text"
                      },
                      "value": "1"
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
                        "text": "Open",
                        "type": "plain_text"
                      },
                      "value": "2"
                    }
                  }
                }
              }
            },
            "botId": "B03PW7RNFGT",
            "close": {
              "emoji": true,
              "text": "Cancel",
              "type": "plain_text"
            },
            "hash": "1659943056.Tx2R5i1l"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "3905422454149.3805673352038.fb9871abc369990a9244e56f1ea61edd",
          "enterpriseInstall": false,
          "team": {
            "domain": "srhsample",
            "id": "T03PPKTAC14",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "view_submission",
          "responseUrls": nil,
          "user": {
            "teamId": "T03PPKTAC14",
            "name": "rehaan.haider",
            "id": "U03PW6G4UAF",
            "username": "rehaan.haider"
          },
          "cleared": false,
          "token": "dummy"
        },
        "action_id": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "fdf002ed-d10e-4cf3-8c26-b3ef229d196c",
      "version": "channel",
      "id": "slack",
      "format": "json",
      "controller": "channel/service_bot/experience",
      "action": "create",
      "experience": {
        "app_users": [
          {
            "role": 2,
            "user_id": 7839866231327236000,
            "profile": {
              "is_oauth_done": 0,
              "timezone": "Asia/Kolkata",
              "bot": false,
              "profile_id": 7839866231327236000,
              "name": "rehaan.haider",
              "is_bot": false,
              "profile_unique_id": @agent.email,
              "external_user_id": "U03PW6G4UAF"
            },
            "external_user_id": "7839866231327236008"
          }
        ],
        "client": {
          "channel_unique_id": "T03PPKTAC14",
          "account_id": 1,
          "account_domain": "srh.freshttl.com",
          "account_cname": "",
          "org_id": 460372376810632640,
          "name": "srh sample",
          "owner_application_id": 3,
          "application_id": 15,
          "channel_id": 7839866231326594000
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
                  "blockId": "requester",
                  "dispatchAction": false,
                  "hint": nil,
                  "optional": false,
                  "label": {
                    "emoji": true,
                    "text": "Search a requester",
                    "type": "plain_text"
                  },
                  "type": "input",
                  "element": {
                    "multiline": false,
                    "minLength": nil,
                    "actionId": "plain_text_input-action",
                    "placeholder": nil,
                    "type": "plain_text_input",
                    "initialValue": @agent.email,
                    "maxLength": nil,
                    "dispatchActionConfig": {
                      "triggerActionsOn": [
                        "on_enter_pressed"
                      ]
                    }
                  }
                },
                {
                  "blockId": "subject",
                  "dispatchAction": false,
                  "hint": nil,
                  "optional": false,
                  "label": {
                    "emoji": true,
                    "text": "Subject",
                    "type": "plain_text"
                  },
                  "type": "input",
                  "element": {
                    "multiline": false,
                    "minLength": nil,
                    "actionId": "plain_text_input-action",
                    "placeholder": nil,
                    "type": "plain_text_input",
                    "initialValue": nil,
                    "maxLength": nil,
                    "dispatchActionConfig": {
                      "triggerActionsOn": [
                        "on_enter_pressed"
                      ]
                    }
                  }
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
                    "initialOption": {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Open",
                        "type": "plain_text"
                      },
                      "value": "2",
                      "url": nil
                    },
                    "options": [
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Open",
                          "type": "plain_text"
                        },
                        "value": "2",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Pending",
                          "type": "plain_text"
                        },
                        "value": "3",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Resolved",
                          "type": "plain_text"
                        },
                        "value": "4",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Closed",
                          "type": "plain_text"
                        },
                        "value": "5",
                        "url": nil
                      }
                    ],
                    "actionId": "static_select-action",
                    "optionGroups": nil,
                    "placeholder": {
                      "emoji": true,
                      "text": "Pick an option",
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
                    "initialOption": {
                      "description": nil,
                      "text": {
                        "emoji": true,
                        "text": "Low",
                        "type": "plain_text"
                      },
                      "value": "1",
                      "url": nil
                    },
                    "options": [
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Low",
                          "type": "plain_text"
                        },
                        "value": "1",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Medium",
                          "type": "plain_text"
                        },
                        "value": "2",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "High",
                          "type": "plain_text"
                        },
                        "value": "3",
                        "url": nil
                      },
                      {
                        "description": nil,
                        "text": {
                          "emoji": true,
                          "text": "Urgent",
                          "type": "plain_text"
                        },
                        "value": "4",
                        "url": nil
                      }
                    ],
                    "actionId": "static_select-action",
                    "optionGroups": nil,
                    "placeholder": {
                      "emoji": true,
                      "text": "Pick an option",
                      "type": "plain_text"
                    },
                    "type": "static_select"
                  }
                },
                {
                  "blockId": "description",
                  "dispatchAction": false,
                  "hint": nil,
                  "optional": false,
                  "label": {
                    "emoji": true,
                    "text": "Description",
                    "type": "plain_text"
                  },
                  "type": "input",
                  "element": {
                    "multiline": true,
                    "minLength": nil,
                    "actionId": "plain_text_input-action",
                    "placeholder": nil,
                    "type": "plain_text_input",
                    "initialValue": "laptop",
                    "maxLength": nil,
                    "dispatchActionConfig": {
                      "triggerActionsOn": [
                        "on_enter_pressed"
                      ]
                    }
                  }
                }
              ],
              "externalId": "",
              "privateMetadata": "{\"group_id\":nil,\"parent_thread_id\":nil,\"trace_id\":\"f53b8c90-30d4-47d8-a2fc-fb369a040234\",\"response_url\":\"https://hooks.slack.com/actions/T03PPKTAC14/3908276482643/bI02BUAmDybKBf3QHnHWgm1x\",\"is_helpful\":false,\"ts\":nil,\"channel_id\":7839866231326593607,\"is_conversation\":false,\"external_group_id\":\"D03PW9EAAKC\",\"ask_feedback\":true}",
              "type": "modal",
              "title": {
                "emoji": true,
                "text": "Raise a Ticket",
                "type": "plain_text"
              },
              "clearOnClose": false,
              "previousViewId": nil,
              "appInstalledTeamId": "T03PPKTAC14",
              "rootViewId": "V03T301M6RF",
              "submitDisabled": nil,
              "callbackId": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM",
              "teamId": "T03PPKTAC14",
              "appId": "A01JPL1QGSK",
              "notifyOnClose": false,
              "id": "V03T301M6RF",
              "state": {
                "values": {
                  "requester": {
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
                      "value": "rehaan.haider@freshworks.com",
                      "selectedOption": nil
                    }
                  },
                  "subject": {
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
                      "value": "aaasss",
                      "selectedOption": nil
                    }
                  },
                  "description": {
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
                      "value": "laptop",
                      "selectedOption": nil
                    }
                  },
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
                          "text": "Low",
                          "type": "plain_text"
                        },
                        "value": "1"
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
                          "text": "Open",
                          "type": "plain_text"
                        },
                        "value": "2"
                      }
                    }
                  }
                }
              },
              "botId": "B03PW7RNFGT",
              "close": {
                "emoji": true,
                "text": "Cancel",
                "type": "plain_text"
              },
              "hash": "1659943056.Tx2R5i1l"
            },
            "apiAppId": "A01JPL1QGSK",
            "enterprise": nil,
            "triggerId": "3905422454149.3805673352038.fb9871abc369990a9244e56f1ea61edd",
            "enterpriseInstall": false,
            "team": {
              "domain": "srhsample",
              "id": "T03PPKTAC14",
              "enterpriseId": nil,
              "enterpriseName": nil
            },
            "type": "view_submission",
            "responseUrls": nil,
            "user": {
              "teamId": "T03PPKTAC14",
              "name": "rehaan.haider",
              "id": "U03PW6G4UAF",
              "username": "rehaan.haider"
            },
            "cleared": false,
            "token": "dummy"
          },
          "action_id": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM",
          "scope": "DM"
        },
        "channel_type": "SLACK",
        "request_id": "fdf002ed-d10e-4cf3-8c26-b3ef229d196c",
        "version": "channel",
        "id": "slack"
      },
      "ticket_url": "https://localhost.freshservice-dev.com/support/tickets/72",
      "ticket_id": 72,
      "user_email": @agent.email
    }.with_indifferent_access
  end

  def output_payload
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: "*Please tell me why I could not help you.*",
          blocks: [
            {
              type: "divider"
            },
            {
              type: "section",
              text: {
                type: "mrkdwn",
                text: "*Please tell me why I could not help you.*"
              }
            },
            {
              type: "section",
              text: {
                type: "mrkdwn",
                text: "Your feedback will help improve the quality of suggestions."
              }
            },
            {
              type: "actions",
              elements: [
                {
                  type: "radio_buttons",
                  action_id: "FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM",
                  options: [
                    {
                      text: {
                        type: "plain_text",
                        text: "Responses shown were completely unrelated to the query.",
                        emoji: true
                      },
                      value: "{\"trace_id\":\"f53b8c90-30d4-47d8-a2fc-fb369a040234\",\"conversation_id\":null,\"feedback\":\"irrelevant_intent\"}"
                    },
                    {
                      text: {
                        type: "plain_text",
                        text: "Responses shown were related to the query, but not what I am looking for.",
                        emoji: true
                      },
                      value: "{\"trace_id\":\"f53b8c90-30d4-47d8-a2fc-fb369a040234\",\"conversation_id\":null,\"feedback\":\"shown_irrelevant_responses\"}"
                    }
                  ]
                }
              ]
            }
          ]
        }
      },
      realm: "slack",
      realm_thread_id: nil,
      realm_workspace_id: nil,
      reference_id: nil,
      user_email: @agent.email
    }.with_indifferent_access
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end
end
