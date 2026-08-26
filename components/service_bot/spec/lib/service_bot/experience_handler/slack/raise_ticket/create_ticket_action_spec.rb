# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction do
  include Ticket::TicketFieldsSpecHelper
  include TicketHelper
  include WorkspaceHelper
  include ClientHelper

  before { @agent.make_current }

  # rubocop:disable all
  def params(data)
    {
  "app_users": [
    {
      "role": 2,
      "user_id": 7839866231326642885,
      "profile": {
        "is_oauth_done": 1,
        "timezone": "Asia/Kolkata",
        "bot": false,
        "profile_id": 7839866231326642805,
        "name": "Kanimozhi Elumalai",
        "is_bot": false,
        "profile_unique_id": "sample@freshservice.com",
        "external_user_id": "U029CR72Y6A"
      }
    }
  ],
  "client": {
    "channel_unique_id": "T0294QW743Z",
    "account_id":  1,
    "account_domain": "vachannel1.freshmrr.com",
    "account_cname": "",
    "name": "vachannel1",
    "owner_application_id": 3,
    "channel_id": 7839866231326566085,
    "application_id": 15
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
            "blockId": "yesno_610000853",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "yes/no",
              "type": "plain_text"
            },
            "type": "input",
            "element": {
              "confirm": nil,
              "initialOptions": nil,
              "options": [
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "Yes",
                    "type": "plain_text"
                  },
                  "value": "true",
                  "url": nil
                }
              ],
              "actionId": "checkboxes-action",
              "type": "checkboxes"
            }
          },
          {
            "blockId": "requester",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "Requester",
              "type": "plain_text"
            },
            "type": "input",
            "element": {
              "multiline": false,
              "minLength": nil,
              "actionId": "plain_text_input-action",
              "placeholder": nil,
              "type": "plain_text_input",
              "initialValue": "sample@freshservice.com",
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
              "initialValue": "raise a ticket",
              "maxLength": nil,
              "dispatchActionConfig": {
                "triggerActionsOn": [
                  "on_enter_pressed"
                ]
              }
            }
          },
          {
            "blockId": "name_610000853",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "name",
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
            "blockId": "{\"block_id\":\"no_610000853\",\"vl\":\"1\"}",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "no",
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
            "blockId": "t5Qx1",
            "text": {
              "text": "*Date time*",
              "type": "mrkdwn",
              "verbatim": false
            },
            "type": "section",
            "fields": nil,
            "accessory": nil
          },
          {
            "blockId": "date_time_610000853_date",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "Date",
              "type": "plain_text"
            },
            "type": "input",
            "element": {
              "confirm": nil,
              "actionId": "datepicker-action",
              "placeholder": {
                "emoji": true,
                "text": "Select a date",
                "type": "plain_text"
              },
              "type": "datepicker",
              "initialDate": nil
            }
          },
          {
            "blockId": "date_time_610000853_time",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "Time",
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
                    "text": "12:00 AM",
                    "type": "plain_text"
                  },
                  "value": "12:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:15 AM",
                    "type": "plain_text"
                  },
                  "value": "12:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:30 AM",
                    "type": "plain_text"
                  },
                  "value": "12:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:45 AM",
                    "type": "plain_text"
                  },
                  "value": "12:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:00 AM",
                    "type": "plain_text"
                  },
                  "value": "01:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:15 AM",
                    "type": "plain_text"
                  },
                  "value": "01:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:30 AM",
                    "type": "plain_text"
                  },
                  "value": "01:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:45 AM",
                    "type": "plain_text"
                  },
                  "value": "01:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:00 AM",
                    "type": "plain_text"
                  },
                  "value": "02:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:15 AM",
                    "type": "plain_text"
                  },
                  "value": "02:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:30 AM",
                    "type": "plain_text"
                  },
                  "value": "02:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:45 AM",
                    "type": "plain_text"
                  },
                  "value": "02:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:00 AM",
                    "type": "plain_text"
                  },
                  "value": "03:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:15 AM",
                    "type": "plain_text"
                  },
                  "value": "03:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:30 AM",
                    "type": "plain_text"
                  },
                  "value": "03:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:45 AM",
                    "type": "plain_text"
                  },
                  "value": "03:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:00 AM",
                    "type": "plain_text"
                  },
                  "value": "04:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:15 AM",
                    "type": "plain_text"
                  },
                  "value": "04:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:30 AM",
                    "type": "plain_text"
                  },
                  "value": "04:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:45 AM",
                    "type": "plain_text"
                  },
                  "value": "04:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:00 AM",
                    "type": "plain_text"
                  },
                  "value": "05:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:15 AM",
                    "type": "plain_text"
                  },
                  "value": "05:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:30 AM",
                    "type": "plain_text"
                  },
                  "value": "05:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:45 AM",
                    "type": "plain_text"
                  },
                  "value": "05:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:00 AM",
                    "type": "plain_text"
                  },
                  "value": "06:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:15 AM",
                    "type": "plain_text"
                  },
                  "value": "06:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:30 AM",
                    "type": "plain_text"
                  },
                  "value": "06:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:45 AM",
                    "type": "plain_text"
                  },
                  "value": "06:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:00 AM",
                    "type": "plain_text"
                  },
                  "value": "07:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:15 AM",
                    "type": "plain_text"
                  },
                  "value": "07:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:30 AM",
                    "type": "plain_text"
                  },
                  "value": "07:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:45 AM",
                    "type": "plain_text"
                  },
                  "value": "07:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:00 AM",
                    "type": "plain_text"
                  },
                  "value": "08:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:15 AM",
                    "type": "plain_text"
                  },
                  "value": "08:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:30 AM",
                    "type": "plain_text"
                  },
                  "value": "08:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:45 AM",
                    "type": "plain_text"
                  },
                  "value": "08:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:00 AM",
                    "type": "plain_text"
                  },
                  "value": "09:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:15 AM",
                    "type": "plain_text"
                  },
                  "value": "09:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:30 AM",
                    "type": "plain_text"
                  },
                  "value": "09:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:45 AM",
                    "type": "plain_text"
                  },
                  "value": "09:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:00 AM",
                    "type": "plain_text"
                  },
                  "value": "10:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:15 AM",
                    "type": "plain_text"
                  },
                  "value": "10:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:30 AM",
                    "type": "plain_text"
                  },
                  "value": "10:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:45 AM",
                    "type": "plain_text"
                  },
                  "value": "10:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:00 AM",
                    "type": "plain_text"
                  },
                  "value": "11:00 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:15 AM",
                    "type": "plain_text"
                  },
                  "value": "11:15 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:30 AM",
                    "type": "plain_text"
                  },
                  "value": "11:30 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:45 AM",
                    "type": "plain_text"
                  },
                  "value": "11:45 AM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:00 PM",
                    "type": "plain_text"
                  },
                  "value": "12:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:15 PM",
                    "type": "plain_text"
                  },
                  "value": "12:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:30 PM",
                    "type": "plain_text"
                  },
                  "value": "12:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "12:45 PM",
                    "type": "plain_text"
                  },
                  "value": "12:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:00 PM",
                    "type": "plain_text"
                  },
                  "value": "01:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:15 PM",
                    "type": "plain_text"
                  },
                  "value": "01:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:30 PM",
                    "type": "plain_text"
                  },
                  "value": "01:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "01:45 PM",
                    "type": "plain_text"
                  },
                  "value": "01:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:00 PM",
                    "type": "plain_text"
                  },
                  "value": "02:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:15 PM",
                    "type": "plain_text"
                  },
                  "value": "02:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:30 PM",
                    "type": "plain_text"
                  },
                  "value": "02:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "02:45 PM",
                    "type": "plain_text"
                  },
                  "value": "02:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:00 PM",
                    "type": "plain_text"
                  },
                  "value": "03:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:15 PM",
                    "type": "plain_text"
                  },
                  "value": "03:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:30 PM",
                    "type": "plain_text"
                  },
                  "value": "03:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "03:45 PM",
                    "type": "plain_text"
                  },
                  "value": "03:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:00 PM",
                    "type": "plain_text"
                  },
                  "value": "04:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:15 PM",
                    "type": "plain_text"
                  },
                  "value": "04:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:30 PM",
                    "type": "plain_text"
                  },
                  "value": "04:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "04:45 PM",
                    "type": "plain_text"
                  },
                  "value": "04:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:00 PM",
                    "type": "plain_text"
                  },
                  "value": "05:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:15 PM",
                    "type": "plain_text"
                  },
                  "value": "05:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:30 PM",
                    "type": "plain_text"
                  },
                  "value": "05:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "05:45 PM",
                    "type": "plain_text"
                  },
                  "value": "05:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:00 PM",
                    "type": "plain_text"
                  },
                  "value": "06:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:15 PM",
                    "type": "plain_text"
                  },
                  "value": "06:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:30 PM",
                    "type": "plain_text"
                  },
                  "value": "06:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "06:45 PM",
                    "type": "plain_text"
                  },
                  "value": "06:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:00 PM",
                    "type": "plain_text"
                  },
                  "value": "07:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:15 PM",
                    "type": "plain_text"
                  },
                  "value": "07:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:30 PM",
                    "type": "plain_text"
                  },
                  "value": "07:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "07:45 PM",
                    "type": "plain_text"
                  },
                  "value": "07:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:00 PM",
                    "type": "plain_text"
                  },
                  "value": "08:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:15 PM",
                    "type": "plain_text"
                  },
                  "value": "08:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:30 PM",
                    "type": "plain_text"
                  },
                  "value": "08:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "08:45 PM",
                    "type": "plain_text"
                  },
                  "value": "08:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:00 PM",
                    "type": "plain_text"
                  },
                  "value": "09:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:15 PM",
                    "type": "plain_text"
                  },
                  "value": "09:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:30 PM",
                    "type": "plain_text"
                  },
                  "value": "09:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "09:45 PM",
                    "type": "plain_text"
                  },
                  "value": "09:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:00 PM",
                    "type": "plain_text"
                  },
                  "value": "10:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:15 PM",
                    "type": "plain_text"
                  },
                  "value": "10:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:30 PM",
                    "type": "plain_text"
                  },
                  "value": "10:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "10:45 PM",
                    "type": "plain_text"
                  },
                  "value": "10:45 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:00 PM",
                    "type": "plain_text"
                  },
                  "value": "11:00 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:15 PM",
                    "type": "plain_text"
                  },
                  "value": "11:15 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:30 PM",
                    "type": "plain_text"
                  },
                  "value": "11:30 PM",
                  "url": nil
                },
                {
                  "description": nil,
                  "text": {
                    "emoji": true,
                    "text": "11:45 PM",
                    "type": "plain_text"
                  },
                  "value": "11:45 PM",
                  "url": nil
                }
              ],
              "actionId": "static_select-action",
              "optionGroups": nil,
              "placeholder": {
                "emoji": true,
                "text": "Select a time",
                "type": "plain_text"
              },
              "type": "static_select"
            }
          },
          {
            "blockId": "{\"block_id\":\"deci_610000853\",\"vl\":\"2\"}",
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "Deci",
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
            "blockId": 'custom_dropdown',
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "Custom Dropdown",
              "type": "section_select_field-action"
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
            "blockId": 'custom_dropdown_without_section',
            "dispatchAction": false,
            "hint": nil,
            "optional": false,
            "label": {
              "emoji": true,
              "text": "Custom Dropdown",
              "type": "section_select_field-action"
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
        ],
        "externalId": "",
        "privateMetadata": "{\"group_id\":7839866231326581698,\"parent_thread_id\":\"1629882783.007900\",\"trace_id\":\"5545cfbd-7025-4367-a299-6d77befea963\",\"response_url\":\"https://hooks.slack.com/actions/T0294QW743Z/2424117313108/oAeID1B44QmpTubsj0VeUThM\"}",
        "type": "modal",
        "title": {
          "emoji": true,
          "text": "Create a ticket",
          "type": "plain_text"
        },
        "clearOnClose": false,
        "previousViewId": nil,
        "appInstalledTeamId": "T0294QW743Z",
        "rootViewId": "V02C9SXQKNE",
        "submitDisabled": nil,
        "callbackId": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP",
        "teamId": "T0294QW743Z",
        "appId": "A01JPL1QGSK",
        "notifyOnClose": false,
        "id": "V02C9SXQKNE",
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
                "value": User.current.email,
                "selectedOption": nil
              }
            },
            "date_time_610000853_date": {
              "datepicker-action": {
                "selectedTime": nil,
                "selectedConversation": nil,
                "selectedChannel": nil,
                "selectedOptions": nil,
                "selectedUsers": nil,
                "selectedChannels": nil,
                "selectedUser": nil,
                "type": "datepicker",
                "selectedDate": "2021-08-26",
                "selectedConversations": nil,
                "value": nil,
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
                "value": data,
                "selectedOption": nil
              }
            },
            "{\"block_id\":\"deci_610000853\",\"vl\":\"2\"}": {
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
                "value": "1.23",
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
                "value": "raise a ticket",
                "selectedOption": nil
              }
            },
            "date_time_610000853_time": {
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
                    "text": "12:00 AM",
                    "type": "plain_text"
                  },
                  "value": "12:00 AM"
                }
              }
            },
            "ticket_type": {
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
                      "text": "Incident",
                      "type": "plain_text"
                      },
                    "value": "1000011468"
                  }
                }
              },
            "yesno_610000853": {
              "checkboxes-action": {
                "selectedTime": nil,
                "selectedConversation": nil,
                "selectedChannel": nil,
                "selectedOptions": [
                  {
                    "text": {
                      "emoji": true,
                      "text": "Yes",
                      "type": "plain_text"
                    },
                    "value": "true"
                  }
                ],
                "selectedUsers": nil,
                "selectedChannels": nil,
                "selectedUser": nil,
                "type": "checkboxes",
                "selectedDate": nil,
                "selectedConversations": nil,
                "value": nil,
                "selectedOption": nil
              }
            },
            "{\"block_id\":\"no_610000853\",\"vl\":\"1\"}": {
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
                "value": "123",
                "selectedOption": nil
              }
            },
            "name_610000853": {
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
                "value": "test",
                "selectedOption": nil
              }
            },
            "custom_text_1": {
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
                "value": "custom_text_1 value",
                "selectedOption": nil
              }
            },
            "custom_dropdown_1": {
              "section_select_field-action": {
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
                "value": "{\"value\":\"First Choice\",\"id\":1}",
                "selectedOption": {
                  "text": {
                    "emoji": true,
                    "text": "Custom Dropdown",
                    "type": "static-select"
                  },
                  "value": "{\"value\":\"First Choice\",\"id\":1}"
                }
              }
            },
            "dropdown_field": {
              "section_select_field-action": {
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
                "value": "12345",
                "selectedOption": {
                  "text": {
                    "emoji": true,
                    "text": "Custom Dropdown",
                    "type": "static-select"
                  },
                  "value": "12345"
                }
              }
            },
            "custom_multi_dropdown": {
              "multi_static_select-action": {
                "selectedTime": nil,
                "selectedConversation": nil,
                "selectedChannel": nil,
                "selectedOptions": [
                  {
                    "text": {
                      "type": "plain_text",
                      "text": "*this is plain_text text*",
                      "emoji": true
                    },
                    "value": "India"
                  },
                  {
                    "text": {
                      "type": "plain_text",
                      "text": "*this is plain_text text*",
                      "emoji": true
                    },
                    "value": "England"
                  }
                ],
                "selectedUsers": nil,
                "selectedChannels": nil,
                "selectedUser": nil,
                "type": "plain_text_input",
                "selectedDate": nil,
                "selectedConversations": nil,
                "value": "First Choice 1",
                "selectedOption": nil
              }
            }
          }
        },
        "botId": "B029CQ7BV8E",
        "close": {
          "emoji": true,
          "text": "Cancel",
          "type": "plain_text"
        },
        "hash": "1629883831.06Uk9zII"
      },
      "apiAppId": "A01JPL1QGSK",
      "enterprise": nil,
      "triggerId": "2417917139218.2310846242135.2737b62b4493ca7ba112c834f9460d8e",
      "enterpriseInstall": false,
      "team": {
        "domain": "vachannel1",
        "id": "T0294QW743Z",
        "enterpriseId": nil,
        "enterpriseName": nil
      },
      "type": "view_submission",
      "responseUrls": nil,
      "user": {
        "teamId": "T0294QW743Z",
        "name": "kanimozhi.elumalai",
        "id": "U029CR72Y6A",
        "username": "kanimozhi.elumalai"
      },
      "cleared": false,
      "token": "dummy"
    },
    "action_id": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP",
    "scope": "GROUP"
  },
  "channel_type": "SLACK",
  "request_id": "55fe5ca2-66e3-46f3-abb0-07f2ec6187dc",
  "version": "channel",
  "id": "slack"
    }.with_indifferent_access
  end

  def conversation_params
    {"app_users": [{"role": 2, "user_id": 7839866231326653000, "profile": {"is_oauth_done": 0, "timezone": "Asia/Kolkata", "bot": false, "profile_id": 7839866231326653000, "name": "Siva Kumar", "is_bot": false, "profile_unique_id": "sample@freshservice.com", "external_user_id": "U02FGE54GMN"}, "external_user_id": "7839866231326653294"}], "client": {"channel_unique_id": "T0294QW743Z", "account_id": 1, "account_domain": "vachannel1.freshmrr.com", "account_cname": "", "name": "vachannel1", "owner_application_id": 3, "application_id": 15, "channel_id": 7839866231326566085}, "action_block": {"payload_type": "view_submission", "payload": {"view": {"submit": {"emoji": true, "text": "Submit", "type": "plain_text"}, "blocks": [{"blockId": "requester", "dispatchAction": false, "hint": nil, "optional": false, "label": {"emoji": true, "text": "Search a requester", "type": "plain_text"}, "type": "input", "element": {"multiline": false, "minLength": nil, "actionId": "plain_text_input-action", "placeholder": nil, "type": "plain_text_input", "initialValue": "sivakumar.arumugam@freshworks.com", "maxLength": nil, "dispatchActionConfig": {"triggerActionsOn": ["on_enter_pressed"]}}}, {"blockId": "subject", "dispatchAction": false, "hint": nil, "optional": true, "label": {"emoji": true, "text": "Subject", "type": "plain_text"}, "type": "input", "element": {"multiline": false, "minLength": nil, "actionId": "plain_text_input-action", "placeholder": nil, "type": "plain_text_input", "initialValue": nil, "maxLength": nil, "dispatchActionConfig": {"triggerActionsOn": ["on_enter_pressed"]}}}, {"blockId": "agent", "dispatchAction": true, "hint": nil, "optional": false, "label": {"emoji": true, "text": "Kani", "type": "plain_text"}, "type": "input", "element": {"confirm": nil, "initialOption": nil, "options": nil, "actionId": "{\"action_id\": \"FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM\", \"hash\": 1645521814, \"field_type\": \"static_select-action\"}", "optionGroups": [{"options": [{"description": nil, "text": {"emoji": true, "text": "Amala Ray", "type": "plain_text"}, "value": "10177", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "blahblah", "type": "plain_text"}, "value": "10046", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Daksh Jain", "type": "plain_text"}, "value": "9966", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Empty  agent", "type": "plain_text"}, "value": "10032", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Gnanasuriyan Gnanaoli", "type": "plain_text"}, "value": "9965", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Jaleen R", "type": "plain_text"}, "value": "10011", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Kani E", "type": "plain_text"}, "value": "9964", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Maganth Setharaman", "type": "plain_text"}, "value": "9979", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Murali M", "type": "plain_text"}, "value": "10023", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Rohit Lotr", "type": "plain_text"}, "value": "9989", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Saagarika Gosu", "type": "plain_text"}, "value": "9957", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Shakthignanavel Thangavel", "type": "plain_text"}, "value": "9962", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Siva A", "type": "plain_text"}, "value": "9984", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Siva kumar", "type": "plain_text"}, "value": "10280", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Sudheer kumar", "type": "plain_text"}, "value": "10008", "url": nil}], "label": {"emoji": true, "text": "All Agents", "type": "plain_text"}}], "placeholder": {"emoji": true, "text": "Pick an option", "type": "plain_text"}, "type": "static_select"}}, {"blockId": "description", "dispatchAction": false, "hint": nil, "optional": true, "label": {"emoji": true, "text": "Description", "type": "plain_text"}, "type": "input", "element": {"multiline": true, "minLength": nil, "actionId": "plain_text_input-action", "placeholder": nil, "type": "plain_text_input", "initialValue": "Raise a ticket", "maxLength": nil, "dispatchActionConfig": {"triggerActionsOn": ["on_enter_pressed"]}}}], "externalId": "", "privateMetadata": "{\"group_id\": 7839866231326581698,\"parent_thread_id\":\"1629882783.007900\",\"trace_id\":\"5545cfbd-7025-4367-a299-6d77befea963\",\"conversation_id\":\"b075179c-c9cb-4e24-9c9a-3ef432279aa9\",\"response_url\":\"https://hooks.slack.com/actions/T0294QW743Z/2424117313108/oAeID1B44QmpTubsj0VeUThM\", \"is_helpful\": true, \"ts\": \"1644300133.606279\", \"channel_id\": 7839866231326566085, \"is_conversation\": true, \"external_group_id\": \"C02AMGWTWVC\"}", "type": "modal", "title": {"emoji": true, "text": "Raise a Ticket", "type": "plain_text"}, "clearOnClose": false, "previousViewId": nil, "appInstalledTeamId": "T0294QW743Z", "rootViewId": "V0345UBPG84", "submitDisabled": nil, "callbackId": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM", "teamId": "T0294QW743Z", "appId": "A01JPL1QGSK", "notifyOnClose": false, "id": "V0345UBPG84", "state": {"values": {"requester": {"plain_text_input-action": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "plain_text_input", "selectedDate": nil, "selectedConversations": nil, "value": "sample@freshservice.com", "selectedOption": nil}}, "agent": {"{\"action_id\": \"FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM\", \"hash\": 1645521814, \"field_type\": \"static_select-action\"}": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "static_select", "selectedDate": nil, "selectedConversations": nil, "value": nil, "selectedOption": {"text": {"emoji": true, "text": "Daksh Jain", "type": "plain_text"}, "value": "9966"}}}, "subject": {"plain_text_input-action": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "plain_text_input", "selectedDate": nil, "selectedConversations": nil, "value": "Testing slack shortcut create ticket", "selectedOption": nil}}, "description": {"plain_text_input-action": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "plain_text_input", "selectedDate": nil, "selectedConversations": nil, "value": "Raise a ticket. Testing slack shortcut create ticket Should it work? May be need to check", "selectedOption": nil}}}}, "botId": "B029CQ7BV8E", "close": {"emoji": true, "text": "Cancel", "type": "plain_text"}, "hash": "1645521814.Vk6ifqwx"}, "apiAppId": "A01JPL1QGSK", "enterprise": nil, "triggerId": "3139645792242.2310846242135.874c85bac6cc60c6261e34f8fda1a754", "enterpriseInstall": false, "team": {"domain": "vachannel1", "id": "T0294QW743Z", "enterpriseId": nil, "enterpriseName": nil}, "type": "view_submission", "responseUrls": nil, "user": {"teamId": "T0294QW743Z", "name": "shiv609", "id": "U02FGE54GMN", "username": "shiv609"}, "cleared": false, "token": "dummy"}, "action_id": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM", "scope": "DM"}, "channel_type": "SLACK", "request_id": "ab8a6c92-449a-4b04-8ad9-0f074724752d", "version": "channel", "id": "slack"}.with_indifferent_access
  end

  def non_conversational_params
    {"app_users": [{"role": 2, "user_id": 7839866231326653000, "profile": {"is_oauth_done": 0, "timezone": "Asia/Kolkata", "bot": false, "profile_id": 7839866231326653000, "name": "Siva Kumar", "is_bot": false, "profile_unique_id": "sample@freshservice.com", "external_user_id": "U02FGE54GMN"}, "external_user_id": "7839866231326653294"}], "client": {"channel_unique_id": "T0294QW743Z", "account_id": 1, "account_domain": "vachannel1.freshmrr.com", "account_cname": "", "name": "vachannel1", "owner_application_id": 3, "application_id": 15, "channel_id": 7839866231326566085}, "action_block": {"payload_type": "view_submission", "payload": {"view": {"submit": {"emoji": true, "text": "Submit", "type": "plain_text"}, "blocks": [{"blockId": "requester", "dispatchAction": false, "hint": nil, "optional": false, "label": {"emoji": true, "text": "Search a requester", "type": "plain_text"}, "type": "input", "element": {"multiline": false, "minLength": nil, "actionId": "plain_text_input-action", "placeholder": nil, "type": "plain_text_input", "initialValue": "sivakumar.arumugam@freshworks.com", "maxLength": nil, "dispatchActionConfig": {"triggerActionsOn": ["on_enter_pressed"]}}}, {"blockId": "subject", "dispatchAction": false, "hint": nil, "optional": true, "label": {"emoji": true, "text": "Subject", "type": "plain_text"}, "type": "input", "element": {"multiline": false, "minLength": nil, "actionId": "plain_text_input-action", "placeholder": nil, "type": "plain_text_input", "initialValue": nil, "maxLength": nil, "dispatchActionConfig": {"triggerActionsOn": ["on_enter_pressed"]}}}, {"blockId": "agent", "dispatchAction": true, "hint": nil, "optional": false, "label": {"emoji": true, "text": "Kani", "type": "plain_text"}, "type": "input", "element": {"confirm": nil, "initialOption": nil, "options": nil, "actionId": "{\"action_id\": \"FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM\", \"hash\": 1645521814, \"field_type\": \"static_select-action\"}", "optionGroups": [{"options": [{"description": nil, "text": {"emoji": true, "text": "Amala Ray", "type": "plain_text"}, "value": "10177", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "blahblah", "type": "plain_text"}, "value": "10046", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Daksh Jain", "type": "plain_text"}, "value": "9966", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Empty  agent", "type": "plain_text"}, "value": "10032", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Gnanasuriyan Gnanaoli", "type": "plain_text"}, "value": "9965", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Jaleen R", "type": "plain_text"}, "value": "10011", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Kani E", "type": "plain_text"}, "value": "9964", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Maganth Setharaman", "type": "plain_text"}, "value": "9979", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Murali M", "type": "plain_text"}, "value": "10023", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Rohit Lotr", "type": "plain_text"}, "value": "9989", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Saagarika Gosu", "type": "plain_text"}, "value": "9957", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Shakthignanavel Thangavel", "type": "plain_text"}, "value": "9962", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Siva A", "type": "plain_text"}, "value": "9984", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Siva kumar", "type": "plain_text"}, "value": "10280", "url": nil}, {"description": nil, "text": {"emoji": true, "text": "Sudheer kumar", "type": "plain_text"}, "value": "10008", "url": nil}], "label": {"emoji": true, "text": "All Agents", "type": "plain_text"}}], "placeholder": {"emoji": true, "text": "Pick an option", "type": "plain_text"}, "type": "static_select"}}, {"blockId": "description", "dispatchAction": false, "hint": nil, "optional": true, "label": {"emoji": true, "text": "Description", "type": "plain_text"}, "type": "input", "element": {"multiline": true, "minLength": nil, "actionId": "plain_text_input-action", "placeholder": nil, "type": "plain_text_input", "initialValue": "Raise a ticket", "maxLength": nil, "dispatchActionConfig": {"triggerActionsOn": ["on_enter_pressed"]}}}], "externalId": "", "privateMetadata": "{\"group_id\": 7839866231326581698,\"parent_thread_id\":\"1629882783.007900\",\"trace_id\":\"5545cfbd-7025-4367-a299-6d77befea963\",\"conversation_id\":\"b075179c-c9cb-4e24-9c9a-3ef432279aa9\",\"response_url\":\"https://hooks.slack.com/actions/T0294QW743Z/2424117313108/oAeID1B44QmpTubsj0VeUThM\", \"is_helpful\": true, \"ts\": \"1644300133.606279\", \"channel_id\": 7839866231326566085, \"is_conversation\": false, \"external_group_id\": \"C02AMGWTWVC\"}", "type": "modal", "title": {"emoji": true, "text": "Raise a Ticket", "type": "plain_text"}, "clearOnClose": false, "previousViewId": nil, "appInstalledTeamId": "T0294QW743Z", "rootViewId": "V0345UBPG84", "submitDisabled": nil, "callbackId": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM", "teamId": "T0294QW743Z", "appId": "A01JPL1QGSK", "notifyOnClose": false, "id": "V0345UBPG84", "state": {"values": {"requester": {"plain_text_input-action": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "plain_text_input", "selectedDate": nil, "selectedConversations": nil, "value": "sample@freshservice.com", "selectedOption": nil}}, "agent": {"{\"action_id\": \"FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM\", \"hash\": 1645521814, \"field_type\": \"static_select-action\"}": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "static_select", "selectedDate": nil, "selectedConversations": nil, "value": nil, "selectedOption": {"text": {"emoji": true, "text": "Daksh Jain", "type": "plain_text"}, "value": "9966"}}}, "subject": {"plain_text_input-action": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "plain_text_input", "selectedDate": nil, "selectedConversations": nil, "value": "Testing slack shortcut create ticket", "selectedOption": nil}}, "description": {"plain_text_input-action": {"selectedTime": nil, "selectedConversation": nil, "selectedChannel": nil, "selectedOptions": nil, "selectedUsers": nil, "selectedChannels": nil, "selectedUser": nil, "type": "plain_text_input", "selectedDate": nil, "selectedConversations": nil, "value": "Raise a ticket. Testing slack shortcut create ticket Should it work? May be need to check", "selectedOption": nil}}}}, "botId": "B029CQ7BV8E", "close": {"emoji": true, "text": "Cancel", "type": "plain_text"}, "hash": "1645521814.Vk6ifqwx"}, "apiAppId": "A01JPL1QGSK", "enterprise": nil, "triggerId": "3139645792242.2310846242135.874c85bac6cc60c6261e34f8fda1a754", "enterpriseInstall": false, "team": {"domain": "vachannel1", "id": "T0294QW743Z", "enterpriseId": nil, "enterpriseName": nil}, "type": "view_submission", "responseUrls": nil, "user": {"teamId": "T0294QW743Z", "name": "shiv609", "id": "U02FGE54GMN", "username": "shiv609"}, "cleared": false, "token": "dummy"}, "action_id": "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM", "scope": "DM"}, "channel_type": "SLACK", "request_id": "ab8a6c92-449a-4b04-8ad9-0f074724752d", "version": "channel", "id": "slack"}.with_indifferent_access
  end

  def response
    { "STATUS" => "SUCCESS", "channel" => "C02AMGWTWVC", "ok" => true, "permalink" => "https://vachannel1.slack.com/archives/C02AMGWTWVC/p1644300133606279?thread_ts=1644300133.606279&cid=C02AMGWTWVC" }
  end

  def params_with_ws
    {app_users: [{role: 2, user_id: 7839866231326642885, profile: {is_oauth_done: 1, timezone: "Asia/Kolkata", bot: false, profile_id: 7839866231326642805, name: "Kanimozhi Elumalai", is_bot: false, profile_unique_id: "sample@freshservice.com", external_user_id: "U029CR72Y6A"}}], action_block: {payload_type: "view_submission", payload: {view: {submit: {emoji: true, text: "Submit", type: "plain_text"}, externalId: "", privateMetadata: "{\"group_id\":7839866231326581698,\"parent_thread_id\":\"1629882783.007900\",\"trace_id\":\"5545cfbd-7025-4367-a299-6d77befea963\",\"response_url\":\"https://hooks.slack.com/actions/T0294QW743Z/2424117313108/oAeID1B44QmpTubsj0VeUThM\"}", type: "modal", title: {emoji: true, text: "Create a ticket", type: "plain_text"}, clearOnClose: false, previousViewId: nil, appInstalledTeamId: "T0294QW743Z", rootViewId: "V02C9SXQKNE", submitDisabled: nil, callbackId: "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP", teamId: "T0294QW743Z", appId: "A01JPL1QGSK", notifyOnClose: false, id: "V02C9SXQKNE", state: {values: {workspace_id: {"static_select-action": {selectedTime: nil, selectedConversation: nil, selectedChannel: nil, selectedOptions: nil, selectedUsers: nil, selectedChannels: nil, selectedUser: nil, type: "plain_text_input", selectedDate: nil, selectedConversations: nil, value: "4", selectedOption: {text: {emoji: true, text: "Workspace id", type: "static-select"}, value: "4"}}}}}, botId: "B029CQ7BV8E", close: {emoji: true, text: "Cancel", type: "plain_text"}, hash: "1629883831.06Uk9zII"}, apiAppId: "A01JPL1QGSK", enterprise: nil, triggerId: "2417917139218.2310846242135.2737b62b4493ca7ba112c834f9460d8e", enterpriseInstall: false, team: {domain: "vachannel1", id: "T0294QW743Z", enterpriseId: nil, enterpriseName: nil}, type: "view_submission", responseUrls: nil, user: {teamId: "T0294QW743Z", name: "kanimozhi.elumalai", id: "U029CR72Y6A", username: "kanimozhi.elumalai"}, cleared: false, token: "dummy"}, action_id: "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP", scope: "GROUP"}, channel_type: "SLACK", request_id: "55fe5ca2-66e3-46f3-abb0-07f2ec6187dc", version: "channel", id: "slack"}.with_indifferent_access
  end

  def redis_messages
    {
      "subject"=>"FW-WIFI network is not listed under wifi", 
      "conversation_summary"=>"I have issues with my wifi. The FW-WIFI network is not listed under wifi. The assistant suggested verifying that the WiFi on my device is turned on, ensuring my laptop or MacBook is Azure joined, and contacting the IT Team via email at help@freshworks.com or via the Slack channel #global-help for further assistance if the network is still not listed.", 
      "conversation_history"=>[{"message"=>"These steps did not help. An agent would do I guess.", "user_type"=>"user", "timestamp"=>"2025-02-13T15:34:34Z"}]
    }
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength

  context 'when form have simple fields' do
    it 'returns simple form for inc ticket in slack for agents' do
      # stub
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(Account.current.tickets.first)
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('test')).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form with ticket conversation for inc ticket in slack for agents' do
      # stub
      query_url = "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{conversation_params.dig(:client, :channel_id)}/get-permalink"
      stub_request(:get, query_url).to_return(body: response.to_json, status: 200)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(Account.current.tickets.first)
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: conversation_params).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form with ticket conversation for inc ticket in slack for agents' do
      # stub
      query_url = "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{conversation_params.dig(:client, :channel_id)}/get-permalink"
      stub_request(:get, query_url).to_return(body: response.to_json, status: 200)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(Account.current.tickets.first)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIDEKIQ_REDIS_CIRCUIT_BREAKER).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(true)
      allow(BaseRedis).to receive(:get_key).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(redis_messages.to_json)
      erb_double = instance_double(ERB)
      allow(erb_double).to receive(:result).and_return('{"type":"modal","view":{}}')
      allow(ERB).to receive(:new).and_return(erb_double)
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: conversation_params).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form with pre filled details for inc ticket in slack for agents' do
      # stub
      query_url = "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{conversation_params.dig(:client, :channel_id)}/get-permalink"
      stub_request(:get, query_url).to_return(body: response.to_json, status: 200)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(Account.current.tickets.first)
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIDEKIQ_REDIS_CIRCUIT_BREAKER).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(true)
      allow(BaseRedis).to receive(:get_key).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(redis_messages.to_json)
      erb_double = instance_double(ERB)
      allow(erb_double).to receive(:result).and_return('{"type":"modal","view":{}}')
      allow(ERB).to receive(:new).and_return(erb_double)
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: non_conversational_params).call.keys).to match_array([:type, :view])
    end

    it 'returns error form for inc ticket when fields arent present' do
      # stub
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(false)
      error_obj = ServiceBot::Validators::RaiseIncidentValidation.new({}, true).errors
      error_obj.add(:subject, 'too long subject')
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:all_errors).and_return(error_obj)
      @agent.make_current
      subject_data = 'A paragraph is a series of sentences that are organized and coherent, and are all related to a single topic. Almost every piece of writing you do that is longer than a few sentences should be organized into paragraphs. This is because paragraphs show a reader where the subdivisions of an essay begin and end, and thus help the reader see the organization of the essay and grasp its main points'
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params(subject_data)).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form for inc ticket in slack for requesters' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      # stub
      allow(Helpdesk::Permission::Ticket).to receive(:can_create_ticket?).and_return(false)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('test')).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form for inc ticket in slack for date only field' do
      # stub
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(Account.current.tickets.first)
      @agent.make_current
      field = create_custom_field_ticket('date_123', :date)
      field.required = true
      field.field_options = {'date_only' => true}
      field.save!
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('test')).call.keys).to match_array([:type, :view])
    end
    it 'creates incident ticket in slack with custom textfield' do
      # stub
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      @agent.make_current
      field = create_custom_field_ticket('custom_text', :text)
      field.required = true
      field.save!
      create_ticket_action = ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('test')).call
      expect(create_ticket_action.keys).to match_array([:type, :view])
    end

    context 'creates incident ticket in slack with custom dropdown' do
      it 'when custom drop down has section fields' do
        begin
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
          @agent.make_current
          ticket_section_field = create_custom_dropdown_field_and_add_section({name: 'custom_dropdown'})
          ticket_text_field_number = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, required: true)
          link_custom_field_to_section_field(ticket_section_field, ticket_text_field_number)
          ticket_section_field.reload
          ticket_section_field.required = true
          ticket_section_field.save!
          create_ticket_action = ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('custom_dropdown'))
          expect(create_ticket_action.send(:section_choice_value, 'custom_dropdown_1')).to eq('First Choice')
          expect(create_ticket_action.call.keys).to match_array([:type, :view])
        ensure
          ticket_section_field.destroy
          ticket_text_field_number.destroy
        end
      end
    end

    context 'creates incident ticket in slack with custom dropdown' do
      context 'when custom drop down has no section fields' do
        it 'returns the selected choice value' do
          begin
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
            @agent.make_current
            dropdown_field = create_dropdown_field({field_alias: "dropdown_field", choices: ['First Choice', 'Second Choice']})
            create_ticket_action = ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('dropdown_field'))
            expect(create_ticket_action.send(:section_choice_value, 'dropdown_field')).to eq("12345")
            expect(create_ticket_action.call.keys).to match_array([:type, :view])
          ensure
            dropdown_field.destroy
          end
        end
      end
    end

    context 'creates incident ticket with workspace field when multi workspace mode is true' do
      before do
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
        
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      end

      context 'when workspace is present in the selected values' do
        it 'returns workspace_id value and sets the current workspace' do
          @agent.make_current
          create_ticket_action = ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params_with_ws)
          expect(create_ticket_action.send(:user_input_value, 'workspace_id')).to eq("4")
          expect(Workspace.current.display_id).to eq(2)
          expect(create_ticket_action.call.keys).to match_array([:type, :view])
        end
      end

      context 'when workspace is not present in the selected values and workspace is not editable' do
        it 'current workspace is set to Workspace::PRIMARY_WORKSPACE_DISPLAY_ID' do
          @agent.make_current
          Workspace.primary_workspace
          allow_any_instance_of(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction).to receive(:workspace_editable_in_portal?).and_return(false)
          allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction).to receive(:create_incident).and_return(true)
          ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('test'))
          expect(Workspace.current.display_id).to be 2
        end
      end
    end

    context 'when multi select field is present' do
      it 'creates incident ticket in slack multi dropdown' do
        begin
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
          @agent.make_current
          ticket_field = create_multiselect_dropdown_field({field_alias: "custom_multi_dropdown" })
          create_ticket_action = ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('custom_multi_dropdown'))
          expect(create_ticket_action.send(:multi_dropdown_select_value, 'custom_multi_dropdown')).to match_array(%w[India England])
          expect(create_ticket_action.call.keys).to match_array([:type, :view])
        ensure
          ticket_field.destroy
        end
      end
    end

    context 'when multi modal support is enabled' do
      it 'includes attachments in the payload' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(true)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction).to receive(:send_ticket_created_confirmation_message)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction).to receive(:add_emoji_to_thread)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction).to receive(:success_view).and_return('incident_form')
        create_ticket_action = ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params('test')).call
        expect(create_ticket_action).to eq('incident_form')
      end
    end

    describe '#messages' do
      let(:instance) { described_class.new(params: {}) }
      before do
        instance.instance_variable_set(:@account, nil)
      end

      # it 'returns nil when draft_key is blank' do
      #   expect(instance.send(:messages)).to eq({ 'conversation_history' => [], 'conversation_summary' => '', 'subject' => '' })
      # end

      it 'returns nil if draft key does not exists in redis' do
        allow(instance).to receive(:draft_key).and_return('some_key')
        allow(BaseRedis).to receive(:get_key).with('some_key').and_return(nil)
        expect(instance.send(:messages)).to eq({ 'conversation_history' => [], 'conversation_summary' => '', 'subject' => '' })
      end
    end

    describe '#conversation_history' do
      let(:user) { instance_double(User, name: 'Test User') }
      let(:instance) { described_class.new(params: {}) }
      before do
        allow(instance).to receive(:@user).and_return(user)
        allow(instance).to receive(:messages).and_return(
          {
            'conversation_history' => [
              { 'timestamp' => '2025-02-20T05:46:04Z', 'message' => 'Sample message', 'user_type' => 'bot', 'attachments' => [{ 'id' => 123, 'file_name' => 'file1.png', 'url' => 'https://www.example.com/file1.png?X-Amz-Date=20250613T120000Z&X-Amz-Expires=3600&X-Amz-Signature=abc123', 'file_size' => 0 }] },
              { 'timestamp' => '2025-02-20T05:46:04Z', 'message' => 'Sample message', 'user_type' => 'admin', 'attachments' => [] }
            ]
          }
        )
      end

      it "modifies the user_type to service bot when it is not 'user'" do
        result = instance.send(:conversation_history)
        expect(result[0]['name']).to eq('Servicebot')
        expect(result[1]['name']).to eq('Servicebot')
      end

      it 'returns empty string if conversation history is blank' do
        allow(instance).to receive(:messages).and_return({ 'conversation_history' => [] })
        expect(instance.send(:conversation_history)).to eq([])
      end

      it 'includes attachments if multi modal support is enabled' do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        result = instance.send(:conversation_history)
        expect(result[0]['attachments']).to eq([{ 'file_name' => 'file1.png', 'file_size' => 0, 'id' => 123, 'url' => '' }])
        expect(result[1]['attachments']).to eq([])
      end

      it 'does not include attachments if multi modal support is disabled' do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(false)
        result = instance.send(:conversation_history)
        expect(result[0]['attachments']).to eq([])
        expect(result[1]['attachments']).to eq([])
      end
    end

    describe '#rendered_conversation_history' do
      let(:instance) { described_class.new(params: {}) }
      before do
        allow(instance).to receive(:conversation_history).and_return([])
      end
      it 'returns an empty string when conversation_history is empty' do
        expect(instance.send(:rendered_conversation_history)).to eq('')
      end
    end

    context 'creates incident ticket with workspace field - MSP mode', account_mode: :msp do
      let(:client) { create_client(primary: false) }

      context 'when workspace is present in the selected values' do
        before do
          @agent.make_current
          @agent.workspace_users.create(workspace_id: client.display_id)
        end
        it 'sets the current workspace to users workspace' do
          ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params_with_ws).call
          expect(Workspace.current.display_id).to eq(client.display_id)
        end
      end
    end
  end

  describe 'MSP mode ticket creation', account_mode: :msp do

    before do
      @agent.make_current
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(Account.current.tickets.first)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:all_errors).and_return([])
    end

    let(:action){ServiceBot::ExperienceHandler::Slack::RaiseTicket::CreateTicketAction.new(params: params_with_ws)}

    it 'returns empty errors when ticket is created' do
      action.call
      expect(action.send(:format_active_model_errors, action.send(:ticket))).to be_empty
    end
  end

  describe 'MSP portal URL integration' do
    context 'when account mode is MSP', account_mode: :msp do
      let(:mock_ticket) { double('Ticket', display_id: 123, human_display_id: '#INC-123') }

      before do
        @agent.make_current
      end

      context 'when user is an agent with client portal access' do
        it 'uses MSP portal URL in successful ticket creation flow' do
          action = described_class.new(params: params('test'))
          allow(action).to receive(:ticket).and_return(mock_ticket)
          allow(action).to receive(:create_incident).and_return(true)
          allow(action).to receive(:send_ticket_created_confirmation_message)
          allow(action).to receive(:add_emoji_to_thread)
          
          expected_url = "https://#{Client.msp_client.portal.host}/support/tickets/123"
          expect(mock_ticket).to receive(:support_url).at_least(:once).and_return(expected_url)
          allow(SlackBlockKitBuilder).to receive(:new).and_return(double('Builder', render: 'mocked_view'))
          
          result = action.call
          
          expect(SlackBlockKitBuilder).to have_received(:new).with(
            params: { ticket_url: expected_url, human_display_id: '#INC-123' },
            template: 'ticket_create_modal'
          )
          expect(result).to include(:type => 'VIEW_UPDATE')
        end
      end

      context 'when user is a requester with client portal access' do
        let(:portal) { create_portal }
        let(:client) { create_client(@account, support_portal_id: portal.id) }
        let(:requester) { add_new_user(@account, workspace_id: client.display_id) }

        before do
          allow(requester).to receive(:client).and_return(client)
          requester.make_current
        end

        it 'uses requester portal URL in successful ticket creation flow' do
          action = described_class.new(params: params('test'))
          allow(action).to receive(:ticket).and_return(mock_ticket)
          allow(action).to receive(:create_incident).and_return(true)
          allow(action).to receive(:send_ticket_created_confirmation_message)
          allow(action).to receive(:add_emoji_to_thread)
          
          expected_url = "https://#{client.portal.host}/support/tickets/456"
          expect(mock_ticket).to receive(:support_url).at_least(:once).and_return(expected_url)
          allow(SlackBlockKitBuilder).to receive(:new).and_return(double('Builder', render: 'mocked_view'))
          
          result = action.call
          
          expect(SlackBlockKitBuilder).to have_received(:new).with(
            params: { ticket_url: expected_url, human_display_id: '#INC-123' },
            template: 'ticket_create_modal'
          )
          expect(result).to include(:type => 'VIEW_UPDATE')
        end
      end


      private

      def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
        portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url})
        portal.save!
        portal.reload
      end
    end
  end
end
