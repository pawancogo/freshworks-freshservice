# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicket::NestedFieldChanged do

  # rubocop:disable Style/StringLiterals, Metrics/MethodLength
  def params
    {
      "app_users" => [{
        "role" => 1,
        "user_id" => 7839866231326643084,
        "profile" => {
          "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF"
        }
      }], "client" => {
        "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15
      }, "action_block" => {
        "payload_type" => "block_actions", "payload" => {
          "container" => {
            "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "view", "messageTs" => nil, "app_unfurl" => false, "channelId" => nil
          }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2373471187111.2328432625350.74d0441cd9bf6d4e92d9c0ee63441409", "channel" => nil, "team" => {
            "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil
          }, "type" => "block_actions", "message" => nil, "token" => "dummy", "responseUrl" => nil, "view" => {
            "submit" => {
              "emoji" => true, "text" => "Submit", "type" => "plain_text"
            }, "blocks" => [{
              "blockId" => "requester",
              "dispatchAction" => false,
              "hint" => nil,
              "optional" => false,
              "label" => {
                "emoji" => true, "text" => "Requester", "type" => "plain_text"
              },
              "type" => "input",
              "element" => {
                "multiline" => false, "minLength" => nil, "actionId" => "plain_text_input-action", "placeholder" => nil, "type" => "plain_text_input", "initialValue" => "sample@freshservice.com", "maxLength" => nil, "dispatchActionConfig" => {
                  "triggerActionsOn" => ["on_enter_pressed"]
                }
              }
            }, {
              "blockId" => "subject",
              "dispatchAction" => false,
              "hint" => nil,
              "optional" => false,
              "label" => {
                "emoji" => true, "text" => "Subject", "type" => "plain_text"
              },
              "type" => "input",
              "element" => {
                "multiline" => false, "minLength" => nil, "actionId" => "plain_text_input-action", "placeholder" => nil, "type" => "plain_text_input", "initialValue" => nil, "maxLength" => nil, "dispatchActionConfig" => {
                  "triggerActionsOn" => ["on_enter_pressed"]
                }
              }
            }, {
              "blockId" => "description",
              "dispatchAction" => false,
              "hint" => nil,
              "optional" => false,
              "label" => {
                "emoji" => true, "text" => "Description", "type" => "plain_text"
              },
              "type" => "input",
              "element" => {
                "multiline" => true, "minLength" => nil, "actionId" => "plain_text_input-action", "placeholder" => nil, "type" => "plain_text_input", "initialValue" => "printer issues", "maxLength" => nil, "dispatchActionConfig" => {
                  "triggerActionsOn" => ["on_enter_pressed"]
                }
              }
            }, {
              "blockId" => "category",
              "text" => {
                "text" => "Category", "type" => "mrkdwn", "verbatim" => false
              },
              "type" => "section",
              "fields" => nil,
              "accessory" => {
                "confirm" => nil, "initialOption" => nil, "options" => [{
                  "description" => nil,
                  "text" => {
                    "emoji" => true, "text" => "Hardware", "type" => "plain_text"
                  },
                  "value" => "Hardware",
                  "url" => nil
                }, {
                  "description" => nil,
                  "text" => {
                    "emoji" => true, "text" => "Software", "type" => "plain_text"
                  },
                  "value" => "Software",
                  "url" => nil
                }, {
                  "description" => nil,
                  "text" => {
                    "emoji" => true, "text" => "Network", "type" => "plain_text"
                  },
                  "value" => "Network",
                  "url" => nil
                }, {
                  "description" => nil,
                  "text" => {
                    "emoji" => true, "text" => "Other", "type" => "plain_text"
                  },
                  "value" => "Other",
                  "url" => nil
                }], "actionId" => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP\",\"hash\":null,\"field_type\":\"static_select-action\"}", "optionGroups" => nil, "placeholder" => {
                  "emoji" => true, "text" => "Pick an option", "type" => "plain_text"
                }, "type" => "static_select"
              }
            }], "externalId" => "", "privateMetadata" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629185489.008400\",\"trace_id\":\"8f33efef-8275-4761-ad61-1864a59756c4\",\"response_url\":\"https://hooks.slack.com/actions/T029NCQJDAA/2373467586311/YrhKsqJ4SiKzCuUrm9DYUe1q\"}", "type" => "modal", "title" => {
              "emoji" => true, "text" => "Create a ticket", "type" => "plain_text"
            }, "clearOnClose" => false, "previousViewId" => nil, "appInstalledTeamId" => "T029NCQJDAA", "rootViewId" => "V02C3QAPN8Y", "submitDisabled" => nil, "callbackId" => "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP", "teamId" => "T029NCQJDAA", "appId" => "A01JPL1QGSK", "notifyOnClose" => false, "id" => "V02C3QAPN8Y", "state" => {
              "values" => {
                "requester" => {
                  "plain_text_input-action" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => "sample@freshservice.com", "selectedOption" => nil
                  }
                }, "subject" => {
                  "plain_text_input-action" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => "test", "selectedOption" => nil
                  }
                }, "description" => {
                  "plain_text_input-action" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => "printer issues", "selectedOption" => nil
                  }
                }, "category" => {
                  "{\"action_id\":\"FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP\",\"hash\":null,\"field_type\":\"static_select-action\"}" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "static_select", "selectedDate" => nil, "selectedConversations" => nil, "value" => nil, "selectedOption" => {
                      "text" => {
                        "emoji" => true, "text" => "Hardware", "type" => "plain_text"
                      }, "value" => "Hardware"
                    }
                  }
                }
              }
            }, "botId" => "B029EE5122K", "close" => {
              "emoji" => true, "text" => "Cancel", "type" => "plain_text"
            }, "hash" => "1629189965.rs0ppLv2"
          }, "enterpriseInstall" => false, "state" => nil, "user" => {
            "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli"
          }, "actions" => [{
            "initialOption" => nil,
            "initialConversations" => nil,
            "selectedChannel" => nil,
            "type" => "static_select",
            "selectedDate" => nil,
            "selectedConversations" => nil,
            "initialChannel" => nil,
            "selectedConversation" => nil,
            "selectedOptions" => nil,
            "text" => nil,
            "placeholder" => {
              "emoji" => true, "text" => "Pick an option", "type" => "plain_text"
            },
            "value" => nil,
            "actionTs" => "1629190029.580584",
            "selectedTime" => nil,
            "minQueryLength" => nil,
            "selectedUsers" => nil,
            "initialConversation" => nil,
            "selectedChannels" => nil,
            "selectedUser" => nil,
            "initialUser" => nil,
            "selectedOption" => {
              "text" => {
                "emoji" => true, "text" => "Hardware", "type" => "plain_text"
              }, "value" => "Hardware"
            },
            "url" => nil,
            "initialDate" => nil,
            "initialUsers" => nil,
            "blockId" => "category",
            "confirm" => nil,
            "initialTime" => nil,
            "initialChannels" => nil,
            "initialOptions" => nil,
            "actionId" => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP\",\"hash\":null,\"field_type\":\"static_select-action\"}"
          }]
        }, "action_id" => "FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP", "scope" => "GROUP"
      }, "channel_type" => "SLACK", "request_id" => "fc72aeaf-d9a1-4cdb-b975-795c43883603"
    }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Metrics/MethodLength

  def set_field_required(name, value)
    field = @account.ticket_fields.find_by(name: name)
    field.required = value
    field.save!
  end

  context 'when category field is changed' do
    it 'returns simple ticket view with child field choices of category field' do
      slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
      @agent.make_current
      set_field_required(:category, true)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::NestedFieldChanged.new(params: params).call.keys).to match_array([:type, :view])
    end
  end
end
