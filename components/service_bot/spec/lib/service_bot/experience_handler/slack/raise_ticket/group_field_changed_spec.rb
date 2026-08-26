# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicket::GroupFieldChanged do
  include GroupHelper

  # rubocop:disable Style/StringLiterals, Metrics/MethodLength
  def params(group)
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
          }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2411581561104.2328432625350.1e4a7c748644816237a0cf4135fd4c11", "channel" => nil, "team" => {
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
              "blockId" => "group",
              "text" => {
                "text" => "Group", "type" => "mrkdwn", "verbatim" => false
              },
              "type" => "section",
              "fields" => nil,
              "accessory" => {
                "confirm" => nil, "initialOption" => nil, "options" => nil, "actionId" => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP\",\"hash\":1629185501,\"field_type\":\"static_select-action\"}", "optionGroups" => [{
                  "options" => [{
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Capacity Management Team", "type" => "plain_text"
                    },
                    "value" => group.id.to_s,
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Change Team", "type" => "plain_text"
                    },
                    "value" => "10687",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Database Team", "type" => "plain_text"
                    },
                    "value" => "10689",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Hardware Team", "type" => "plain_text"
                    },
                    "value" => "10690",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Incident Team", "type" => "plain_text"
                    },
                    "value" => "10683",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Major Incident Team", "type" => "plain_text"
                    },
                    "value" => "10684",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Problem Management Team", "type" => "plain_text"
                    },
                    "value" => "10686",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Release Team", "type" => "plain_text"
                    },
                    "value" => "10688",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Service Design Team", "type" => "plain_text"
                    },
                    "value" => "10693",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Service Request Fulfillment Team", "type" => "plain_text"
                    },
                    "value" => "10685",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Supplier Management Team", "type" => "plain_text"
                    },
                    "value" => "10692",
                    "url" => nil
                  }],
                  "label" => {
                    "emoji" => true, "text" => "All Groups", "type" => "plain_text"
                  }
                }], "placeholder" => {
                  "emoji" => true, "text" => "Pick an option", "type" => "plain_text"
                }, "type" => "static_select"
              }
            }, {
              "blockId" => "agent",
              "text" => {
                "text" => "Assigned to", "type" => "mrkdwn", "verbatim" => false
              },
              "type" => "section",
              "fields" => nil,
              "accessory" => {
                "confirm" => nil, "initialOption" => nil, "options" => nil, "actionId" => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_GROUP\",\"hash\":1629185501,\"field_type\":\"static_select-action\"}", "optionGroups" => [{
                  "options" => [{
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Garry Kevin", "type" => "plain_text"
                    },
                    "value" => "10005",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Shakthi T", "type" => "plain_text"
                    },
                    "value" => "10010",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Sudheerkumar.kapalavai", "type" => "plain_text"
                    },
                    "value" => "10004",
                    "url" => nil
                  }, {
                    "description" => nil,
                    "text" => {
                      "emoji" => true, "text" => "Surya", "type" => "plain_text"
                    },
                    "value" => "9968",
                    "url" => nil
                  }],
                  "label" => {
                    "emoji" => true, "text" => "All Agents", "type" => "plain_text"
                  }
                }], "placeholder" => {
                  "emoji" => true, "text" => "Pick an option", "type" => "plain_text"
                }, "type" => "static_select"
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
            }], "externalId" => "", "privateMetadata" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629185489.008400\",\"trace_id\":\"8f33efef-8275-4761-ad61-1864a59756c4\",\"response_url\":\"https://hooks.slack.com/actions/T029NCQJDAA/2381206107782/1N7pPVTrqpHhF6psIP749vrf\"}", "type" => "modal", "title" => {
              "emoji" => true, "text" => "Create a ticket", "type" => "plain_text"
            }, "clearOnClose" => false, "previousViewId" => nil, "appInstalledTeamId" => "T029NCQJDAA", "rootViewId" => "V02C3H0QT7S", "submitDisabled" => nil, "callbackId" => "FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP", "teamId" => "T029NCQJDAA", "appId" => "A01JPL1QGSK", "notifyOnClose" => false, "id" => "V02C3H0QT7S", "state" => {
              "values" => {
                "requester" => {
                  "plain_text_input-action" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => "sample@freshservice.com", "selectedOption" => nil
                  }
                }, "agent" => {
                  "{\"action_id\":\"FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_GROUP\",\"hash\":1629185501,\"field_type\":\"static_select-action\"}" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "static_select", "selectedDate" => nil, "selectedConversations" => nil, "value" => nil, "selectedOption" => nil
                  }
                }, "subject" => {
                  "plain_text_input-action" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => "test", "selectedOption" => nil
                  }
                }, "description" => {
                  "plain_text_input-action" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => "printer issues", "selectedOption" => nil
                  }
                }, "group" => {
                  "{\"action_id\":\"FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP\",\"hash\":1629185501,\"field_type\":\"static_select-action\"}" => {
                    "selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "static_select", "selectedDate" => nil, "selectedConversations" => nil, "value" => nil, "selectedOption" => {
                      "text" => {
                        "emoji" => true, "text" => "Capacity Management Team", "type" => "plain_text"
                      }, "value" => group.id.to_s
                    }
                  }
                }
              }
            }, "botId" => "B029EE5122K", "close" => {
              "emoji" => true, "text" => "Cancel", "type" => "plain_text"
            }, "hash" => "1629185501.IXhzrQWx"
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
            "actionTs" => "1629185552.314908",
            "selectedTime" => nil,
            "minQueryLength" => nil,
            "selectedUsers" => nil,
            "initialConversation" => nil,
            "selectedChannels" => nil,
            "selectedUser" => nil,
            "initialUser" => nil,
            "selectedOption" => {
              "text" => {
                "emoji" => true, "text" => "Capacity Management Team", "type" => "plain_text"
              }, "value" => group.id.to_s
            },
            "url" => nil,
            "initialDate" => nil,
            "initialUsers" => nil,
            "blockId" => "group",
            "confirm" => nil,
            "initialTime" => nil,
            "initialChannels" => nil,
            "initialOptions" => nil,
            "actionId" => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP\",\"hash\":1629185501,\"field_type\":\"static_select-action\"}"
          }]
        }, "action_id" => "FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP", "scope" => "GROUP"
      }, "channel_type" => "SLACK", "request_id" => "0caa9c0d-ba55-4470-9253-8d8cff3860f8"
    }.with_indifferent_access
  end
  # rubocop:disable Style/StringLiterals, Metrics/MethodLength

  def set_agent_field_required(value)
    agent_field = @account.ticket_fields.find_by(name: :agent)
    agent_field.required = value
    agent_field.save!
  end

  context 'when agent field is not mandatory' do
    it 'returns {}' do
      @agent.make_current
      set_agent_field_required(false)
      group = create_group_with_agents(@account, agent_list: [@agent.id] )
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::GroupFieldChanged.new(params: params(group)).call).to eq({})
    end
  end

  context 'when agent field is mandatory' do
    it 'returns slack view with agents under selected group' do
      slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
      @agent.make_current
      set_agent_field_required(true)
      group = create_group_with_agents(@account, agent_list: [@agent.id] )
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::GroupFieldChanged.new(params: params(group)).call.keys).to match_array([:type, :view])
    end
  end
end
