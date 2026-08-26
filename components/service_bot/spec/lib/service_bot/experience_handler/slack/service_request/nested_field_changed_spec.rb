# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::NestedFieldChanged do
  include Catalog::ItemHelper

  # rubocop:disable Style/StringLiterals, Metrics/MethodLength
  def params(display_id: nil)
    {
    "app_users": [
        {
            "role": 1,
            "user_id": 7839866231326657507,
            "profile": {
                "is_oauth_done": 1,
                "timezone": "Asia/Kolkata",
                "bot": false,
                "profile_id": 7839866231326657426,
                "name": "kanimozhi E",
                "is_bot": false,
                "profile_unique_id": "kanimozhielumalaii@gmail.com",
                "external_user_id": "U02PGLPT8N5"
            },
            "external_user_id": "7839866231326657507"
        }
    ],
    "client": {
        "channel_unique_id": "T02P79UT7FB",
        "account_id": 610000900,
        "account_domain": "slack-freshmrr.freshmrr.com",
        "account_cname": "",
        "name": "slack-freshmrr",
        "owner_application_id": 3,
        "channel_id": 7839866231326572853,
        "application_id": 15
    },
    "action_block": {
        "payload_type": "block_actions",
        "payload": {
            "container": {
                "ephemeral": false,
                "attachmentId": nil,
                "text": nil,
                "type": "view",
                "messageTs": nil,
                "app_unfurl": false,
                "channelId": nil
            },
            "apiAppId": "A01JPL1QGSK",
            "enterprise": nil,
            "triggerId": "2824216753634.2789334925521.9a80ec6500d487b28cb4da25838345ba",
            "channel": nil,
            "team": {
                "domain": "slack-freshmrr",
                "id": "T02P79UT7FB",
                "enterpriseId": nil,
                "enterpriseName": nil
            },
            "type": "block_actions",
            "message": nil,
            "token": "dummy",
            "responseUrl": nil,
            "view": {
                "submit": {
                    "emoji": true,
                    "text": "Submit",
                    "type": "plain_text"
                },
                "blocks": [
                    {
                        "blockId": "requester_email",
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
                            "actionId": "requester_email_id",
                            "placeholder": {
                                "emoji": true,
                                "text": "Enter Requester Email",
                                "type": "plain_text"
                            },
                            "type": "plain_text_input",
                            "initialValue": "kanimozhielumalaii@gmail.com",
                            "maxLength": nil,
                            "dispatchActionConfig": {
                                "triggerActionsOn": [
                                    "on_enter_pressed"
                                ]
                            }
                        }
                    },
                    {
                        "blockId": "cf_cat1_610000900",
                        "dispatchAction": true,
                        "hint": nil,
                        "optional": false,
                        "label": {
                            "emoji": true,
                            "text": "cat1",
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
                                        "text": "category 1",
                                        "type": "plain_text"
                                    },
                                    "value": "category 1",
                                    "url": nil
                                },
                                {
                                    "description": nil,
                                    "text": {
                                        "emoji": true,
                                        "text": "category 2",
                                        "type": "plain_text"
                                    },
                                    "value": "category 2",
                                    "url": nil
                                }
                            ],
                            "actionId": "{\"action_id\":\"FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP\",\"hash\":\"1639111839.GLz35rlQ\",\"field_type\":\"static_select-action\"}",
                            "optionGroups": nil,
                            "placeholder": {
                                "emoji": true,
                                "text": "Pick an option",
                                "type": "plain_text"
                            },
                            "type": "static_select"
                        }
                    }
                ],
                "externalId": "",
                "privateMetadata": "{\"display_id\":\"#{display_id}\",\"parent_thread_id\":\"1639109520.000200\",\"group_id\":7839866231326601430,\"trace_id\":\"8fc16908-54b4-416e-b564-696b68145fc4\",\"response_url\":\"https://hooks.slack.com/actions/T02P79UT7FB/2809587407751/vO4R09DDRL4nvV10PC2dpMwy\"}",
                "type": "modal",
                "title": {
                    "emoji": true,
                    "text": "Place Request",
                    "type": "plain_text"
                },
                "clearOnClose": false,
                "previousViewId": nil,
                "appInstalledTeamId": "T02P79UT7FB",
                "rootViewId": "V02QXTP70HE",
                "submitDisabled": nil,
                "callbackId": "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT",
                "teamId": "T02P79UT7FB",
                "appId": "A01JPL1QGSK",
                "notifyOnClose": false,
                "id": "V02QXTP70HE",
                "state": {
                    "values": {
                        "cf_cat1_610000900": {
                            "{\"action_id\":\"FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP\",\"hash\":\"1639111839.GLz35rlQ\",\"field_type\":\"static_select-action\"}": {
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
                                        "text": "category 1",
                                        "type": "plain_text"
                                    },
                                    "value": "category 1"
                                }
                            }
                        },
                        "requester_email": {
                            "requester_email_id": {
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
                                "value": "kanimozhielumalaii@gmail.com",
                                "selectedOption": nil
                            }
                        }
                    }
                },
                "botId": "B02NWUJT9JQ",
                "close": {
                    "emoji": true,
                    "text": "Cancel",
                    "type": "plain_text"
                },
                "hash": "1639111846.goch2Xgx"
            },
            "enterpriseInstall": false,
            "state": nil,
            "user": {
                "teamId": "T02P79UT7FB",
                "name": "kanimozhielumalaii",
                "id": "U02PGLPT8N5",
                "username": "kanimozhielumalaii"
            },
            "actions": [
                {
                    "initialOption": nil,
                    "initialConversations": nil,
                    "selectedChannel": nil,
                    "type": "static_select",
                    "selectedDate": nil,
                    "selectedConversations": nil,
                    "initialChannel": nil,
                    "selectedConversation": nil,
                    "selectedOptions": nil,
                    "text": nil,
                    "placeholder": {
                        "emoji": true,
                        "text": "Pick an option",
                        "type": "plain_text"
                    },
                    "value": nil,
                    "actionTs": "1639111851.343277",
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
                            "text": "category 1",
                            "type": "plain_text"
                        },
                        "value": "category 1"
                    },
                    "url": nil,
                    "initialDate": nil,
                    "initialUsers": nil,
                    "blockId": "cf_cat1_610000900",
                    "confirm": nil,
                    "initialTime": nil,
                    "initialChannels": nil,
                    "initialOptions": nil,
                    "actionId": "{\"action_id\":\"FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP\",\"hash\":\"1639111839.GLz35rlQ\",\"field_type\":\"static_select-action\"}"
                }
            ]
        },
        "action_id": "FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP",
        "scope": "GROUP"
    },
    "channel_type": "SLACK",
    "request_id": "f6c6aabb-a122-4360-ae3f-0c6158195c48",
    "version": "channel",
    "id": "slack"
    }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Metrics/MethodLength

  context 'when category field is changed' do
    it 'returns simple SERVICE_REQUEST view with child field choices of category field' do
      @agent.make_current
      @category = create_service_category
      item = create_service_item(@category.id)
      item.fields = [get_field({type: :nested_field})]
      item.save!
      expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::NestedFieldChanged.new(params: params(display_id: item.display_id)).call.keys).to match_array([:type, :view])
    end
  end
end
