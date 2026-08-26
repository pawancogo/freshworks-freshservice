# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView do
  include WorkspaceHelper
  # rubocop:disable Cop/CopDisableFinder
  def params(passed_options = {})
    passed_options = { query_text: " Printer issues" }.merge(passed_options)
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
            "name": "gnanasuriyan.gnanaoli",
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
        "payload_type": passed_options[:type] || 'block_actions',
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
              "value": { action_id: passed_options[:action_id] || 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP',
                         group_id: 7839866231326582371,
                         parent_thread_id: "1628573950.001500",
                         trace_id: nil,
                         "conversation_id": 'b075179c-c9cb-4e24-9c9a-3ef432279aa9',
                         query_text: passed_options[:query_text]
              }.to_json,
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
              "actionId": passed_options[:action_id] || 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP'
            }
          ]
        },
        "action_id": passed_options[:action_id] || 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP',
        "scope": "GROUP"
      },
      "channel_type": "SLACK",
      "request_id": "37ad6944-b47e-4357-8aab-f805febb53b1",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end

  def ticket_raised_from_message_action_params
    {
      "actionee_user": {
        "role": 1,
        "user_id": 7839866231327299000,
        "profile": {
          "is_oauth_done": 1,
          "timezone": "Asia/Kolkata",
          "bot": false,
          "profile_id": 7839866231327299000,
          "name": "sample1@freshservice.com",
          "is_bot": false,
          "profile_unique_id": "sample1@freshservice.com",
          "external_user_id": "U04UE81J2MP"
        },
        "external_user_id": "7839866231327298890"
      },
      "additional_data": {
        "STATUS": "200",
        "messages": [
          {
            "is_locked": false,
            "client_msg_id": "c6630275-7d71-47a7-ba8d-6c971980e5d6",
            "blocks": [
              {
                "elements": [
                  {
                    "elements": [
                      {
                        "text": "This is public channel ",
                        "type": "text"
                      },
                      {
                        "type": "channel",
                        "channel_id": "C04TV18BFUN"
                      },
                      {
                        "text": " and This is private channel ",
                        "type": "text"
                      },
                      {
                        "type": "channel",
                        "channel_id": "C052381F7T4"
                      },
                      {
                        "text": ". I am ",
                        "type": "text"
                      },
                      {
                        "user_id": "U04UE81J2MP",
                        "type": "user"
                      },
                      {
                        "text": " and The app is ",
                        "type": "text"
                      },
                      {
                        "user_id": "U04UE84DKNV",
                        "type": "user"
                      },
                      {
                        "text": ".",
                        "type": "text"
                      }
                    ],
                    "type": "rich_text_section"
                  }
                ],
                "type": "rich_text",
                "block_id": "3They"
              }
            ],
            "reply_users": [
              "U04UE84DKNV"
            ],
            "team": "T04TYLQFD53",
            "type": "message",
            "reply_count": 1,
            "subscribed": false,
            "thread_ts": "1683087674.970509",
            "reply_users_count": 1,
            "text": "This is public channel <#C04TV18BFUN|general> and This is private channel <#C052381F7T4|>. I am <@U04UE81J2MP> and The app is <@U04UE84DKNV>.",
            "user": "U04UE81J2MP",
            "ts": "1683087674.970509",
            "latest_reply": "1683090870.378029"
          },
          {
            "bot_profile": {
              "deleted": false,
              "name": "Servicebot Staging",
              "id": "B04U1K98DRQ",
              "team_id": "T04TYLQFD53",
              "icons": {

              },
              "updated": 1683708914,
              "app_id": "A01JPL1QGSK"
            },
            "parent_user_id": "U04UE81J2MP",
            "blocks": [
              {
                "text": {
                  "emoji": true,
                  "text": "Sorry, I couldn't find anything. I'll let a human help you on this one.",
                  "type": "plain_text"
                },
                "type": "section",
                "block_id": "Cyd=e"
              }
            ],
            "thread_ts": "1683087674.970509",
            "text": "Sorry, I couldn't find anything. I'll let a human help you on this one.",
            "team": "T04TYLQFD53",
            "type": "message",
            "user": "U04UE84DKNV",
            "app_id": "A01JPL1QGSK",
            "bot_id": "B04U1K98DRQ",
            "ts": "1683090870.378029"
          }
        ],
        "has_more": false,
        "ok": true,
        "users": [
          {
            "role": 1,
            "user_id": 7839866231327299000,
            "profile": {
              "is_oauth_done": 1,
              "timezone": "Asia/Kolkata",
              "bot": false,
              "profile_id": 7839866231327299000,
              "name": "sample",
              "is_bot": false,
              "profile_unique_id": "sample@freshservice.com",
              "external_user_id": "U04UE81J2MP"
            },
            "external_user_id": "7839866231327298890"
          },
          {
            "role": 2,
            "user_id": 7839866231327299000,
            "profile": {
              "is_oauth_done": 0,
              "timezone": "America/Los_Angeles",
              "bot": true,
              "profile_id": 7839866231327299000,
              "name": "Servicebot Staging",
              "is_bot": true,
              "profile_unique_id": "U04UE84DKNV",
              "external_user_id": "U04UE84DKNV"
            },
            "external_user_id": "7839866231327298891"
          }
        ]
      },
      "app_users": [
        {
          "role": 1,
          "user_id": 7839866231327299000,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231327299000,
            "name": "sample",
            "is_bot": false,
            "profile_unique_id": "sample1@freshservice.com",
            "external_user_id": "U04UE81J2MP"
          },
          "external_user_id": "7839866231327298890"
        }
      ],
      "app_provider": {
        "provider_unique_id": "A01JPL1QGSK",
        "latest_version": {
          "scope": "channels:history,channels:read,channels:manage,chat:write,commands,groups:history,groups:read,groups:write,links:read,links:write,mpim:read,mpim:history,users:read,users:read.email,im:history,app_mentions:read",
          "user_scope": "channels:read,channels:write,chat:write,groups:read,groups:write",
          "version": "2"
        },
        "client_id": "[FILTERED]"
      },
      "client": {
        "channel_unique_id": "T04TYLQFD53",
        "account_id": 940003149,
        "account_domain": "va-in-ms.freshttl.com",
        "account_cname": "",
        "app_version": "2",
        "org_id": 573808051011799740,
        "name": "rails tesing 123",
        "owner_application_id": 3,
        "application_id": 15,
        "channel_id": 7839866231326603000
      },
      "action_block": {
        "payload_type": "message_action",
        "payload": {
          "enterprise": nil,
          "triggerId": "5291501414070.4950704523173.a20e24746b075a272c59f01395ddb849",
          "channel": {
            "name": "privategroup",
            "id": "C052381F7T4"
          },
          "team": {
            "domain": "railstesing123",
            "id": "T04TYLQFD53",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "message_action",
          "message": {
            "itemType": nil,
            "attachments": nil,
            "unfurlLinks": false,
            "replyUsersCount": 1,
            "hidden": false,
            "upload": false,
            "purpose": nil,
            "channel": nil,
            "replyUsers": [
              "U04UE84DKNV"
            ],
            "type": "message",
            "displayAsBot": false,
            "lastRead": "1683090870.378029",
            "subscribed": true,
            "file": nil,
            "starred": false,
            "subtype": nil,
            "clientMsgId": "c6630275-7d71-47a7-ba8d-6c971980e5d6",
            "threadBroadcast": false,
            "intro": false,
            "pinnedTo": nil,
            "root": nil,
            "latestReply": "1683090870.378029",
            "inviter": nil,
            "text": "This is public channel <#C04TV18BFUN|general> and This is private channel <#C052381F7T4|>. I am <@U04UE81J2MP> and The app is <@U04UE84DKNV>.",
            "botId": nil,
            "locked": false,
            "wibblr": false,
            "unfurlMedia": false,
            "item": nil,
            "edited": nil,
            "blocks": [
              {
                "blockId": "3They",
                "elements": [
                  {
                    "elements": [
                      {
                        "style": nil,
                        "text": "This is public channel ",
                        "type": "text"
                      },
                      {
                        "style": nil,
                        "type": "channel",
                        "channelId": "C04TV18BFUN"
                      },
                      {
                        "style": nil,
                        "text": " and This is private channel ",
                        "type": "text"
                      },
                      {
                        "style": nil,
                        "type": "channel",
                        "channelId": "C052381F7T4"
                      },
                      {
                        "style": nil,
                        "text": ". I am ",
                        "type": "text"
                      },
                      {
                        "style": nil,
                        "type": "user",
                        "userId": "U04UE81J2MP"
                      },
                      {
                        "style": nil,
                        "text": " and The app is ",
                        "type": "text"
                      },
                      {
                        "style": nil,
                        "type": "user",
                        "userId": "U04UE84DKNV"
                      },
                      {
                        "style": nil,
                        "text": ".",
                        "type": "text"
                      }
                    ],
                    "type": "rich_text_section"
                  }
                ],
                "type": "rich_text"
              }
            ],
            "parentUserId": nil,
            "team": "T04TYLQFD53",
            "xfiles": nil,
            "icons": nil,
            "botLink": nil,
            "replyCount": 1,
            "replies": nil,
            "files": nil,
            "topic": nil,
            "reactions": nil,
            "botProfile": nil,
            "comment": nil,
            "threadTs": "1683087674.970509",
            "user": "U04UE81J2MP",
            "username": nil,
            "ts": "1683087674.970509"
          },
          "messageTs": "1683087674.970509",
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/app/T04TYLQFD53/5300600214436/OsSa86DbK0yRhrB06tOQJhi4",
          "callbackId": "create_ticket_servicebot",
          "enterpriseInstall": false,
          "user": {
            "teamId": "T04TYLQFD53",
            "name": "sample1",
            "id": "U04UE81J2MP"
          },
          "actionTs": "1684678183.216214"
        },
        "action_id": "create_ticket_servicebot",
        "scope": "DM"
      },
      "channel_type": "SLACK",
      "request_id": "62660628-89f1-4431-8423-93fd60edebce",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end

  def ticket_raised_from_bot_messsage
    ticket_raised_from_message_action_params.deep_merge(
      actionee_user: {
        role: 2,
        user_id: 7839866231326654218,
        profile: {
          is_oauth_done: 0,
          timezone: "America/Los_Angeles",
          bot: true,
          profile_id: 7839866231326654138,
          name: "Servicebot Staging",
          is_bot: true,
          profile_unique_id: "U02EEQE99T2",
          external_user_id: "U02EEQE99T2"
        },
        external_user_id: "7839866231326654218"
      }
    ).with_indifferent_access
  end

  def redis_messages
    {
      'subject' => 'FW-WIFI network is not listed under wifi',
      'conversation_summary' => 'I have issues with my wifi. The FW-WIFI network is not listed under wifi.',
      'conversation_history' => [
        { 'message' => 'These steps did not help. An agent would do I guess.', 'user_type' => 'user', 'timestamp' => '2025-02-13T15:34:34Z' }
      ]
    }
  end

  before(:each) do
    slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
    allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength
  context 'when form have simple fields' do
    context 'when query_text has whitespace characters' do
      it 'parses without errors' do
        expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params({ "query_text": "these\\ntests" }))).to be_truthy
      end
    end

    it 'returns simple form for inc ticket in slack for agents' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(redis_messages.to_json)
      allow(BaseRedis).to receive(:get_key).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(redis_messages.to_json)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params).call.keys).to match_array(%w(blocks callback_id close private_metadata submit title type))
    end

    it 'returns simple form for inc ticket in slack for requesters when shortcut is used' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params({ action_id: 'create_ticket_servicebot' })).call.keys).to match_array(%w(blocks callback_id close private_metadata submit title type))
    end

    it 'returns simple form with prefilled fields when the action is shortcut' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params({ type: 'shortcut' })).call.keys).to match_array(%w(blocks callback_id close private_metadata submit title type))
    end

    it 'returns simple form for inc ticket in slack for requesters' do

      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params).call.keys).to match_array(%w(blocks callback_id close private_metadata submit title type))
    end

    context 'when ticket is raised from message action' do
      it 'gets the message text the source message the action is initiated from' do
        requester = add_new_user(@account)
        requester.helpdesk_agent = false
        requester.save!
        requester.make_current
        raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_message_action_params)
        expect(raise_ticket.send(:query_text)).to eq("<b>sample</b>: This is public channel #general and This is private channel . I am sample and The app is Servicebot Staging.<br>")
      end

      context 'when the source message is from a human user' do
        it "sets the human user's email as the current requester's email" do
          requester = add_new_user(@account)
          requester.helpdesk_agent = false
          requester.save!
          requester.make_current
          raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_message_action_params)
          expect(raise_ticket.send(:user_email)).to eq('sample1@freshservice.com')
        end
      end

      context 'when the source message is from a Bot' do
        it "sets the logged in user's email as the current requester's email" do
          requester = add_new_user(@account)
          requester.helpdesk_agent = false
          requester.save!
          requester.make_current
          raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_bot_messsage)
          expect(raise_ticket.send(:user_email)).to eq('sample1@freshservice.com')
        end
      end

      context 'when the source message is from a message_text' do
        it "gets the message text the source message the action is initiated from" do
          requester = add_new_user(@account)
          requester.make_current
          raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_message_action_params.merge({ action_block: { payload: { message: { text: 'This is public channel <#C04TV18BFUN|general> and This is private channel <#C052381F7T4|>. I am <@U04UE81J2MP> and The app is <@U04UE84DKNV>.' } } } }))
          expect(raise_ticket.send(:message_text)).to eq("This is public channel #general and This is private channel . I am sample and The app is Servicebot Staging.")
        end
      end

      context 'when the source message missing in message_text' do
        it "returns nil" do
          requester = add_new_user(@account)
          requester.make_current
          raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_message_action_params.merge({ action_block: { payload: {} } }))
          expect(raise_ticket.send(:message_text)).to eq(nil)
        end
      end

      context 'when the source message is from a stripped_query_text' do
        it "gets the message text the source message the action is initiated from" do
          requester = add_new_user(@account)
          requester.make_current
          allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ModalStateHelper).to receive(:preserved_context).and_return({ "query_text": 'This is public channel <#C04TV18BFUN|general> and This is private channel <#C052381F7T4|>. I am <@U04UE81J2MP> and The app is <@U04UE84DKNV>.' }.with_indifferent_access)
          raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_message_action_params.merge({ action_block: { payload: { view: { privateMetadata: 'This is public channel <#C04TV18BFUN|general> and This is private channel <#C052381F7T4|>. I am <@U04UE81J2MP> and The app is <@U04UE84DKNV>.'.to_json } } } }))
          expect(raise_ticket.send(:stripped_query_text)).to eq("This is public channel #general and This is private channel . I am sample and The app is Servicebot Staging.")
        end
      end

      context 'when message is from private channel' do
        it "will filter channel and user mention" do
          requester = add_new_user(@account)
          requester.make_current
          raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: ticket_raised_from_message_action_params.merge({ action_block: { payload: { message: { text: 'sfklhreiowls <mailto:ksjklfsjlk@mail.com|ksjklfsjlk@mail.com> ldjkshdyopwjhe <http://gmail.com|gmail.com> sldkjowihwih This is public channel <#C04TV18BFUN|general> and This is private channel <#C052381F7T4|>. I am <@U04UE81J2MP> and The app is <@U04UE84DKNV>.' } } } }).merge!(additional_data: {}))
          expect(raise_ticket.send(:message_text)).to eq("sfklhreiowls <a href=mailto:ksjklfsjlk@mail.com>ksjklfsjlk@mail.com</a> ldjkshdyopwjhe <a href=http://gmail.com>gmail.com</a> sldkjowihwih This is public channel #general and This is private channel . I am  and The app is .")
        end
      end
    end
  end

  before_all do
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
  end

  before do

  end

  context 'when account in multi workspace mode and and default workspace visibility is true' do
    it 'returns template params with workspace field' do
      @agent.make_current
      @primary_ws.make_current
      @account.clear_ticket_fields_from_cache
      @account.ticket_fields.find_by(name: 'workspace_id')&.destroy
      ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([2, 3])
      simple_view_obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params)
      expect(simple_view_obj.send(:template_params).dig(:ticket_fields).first).to eq(ticket_fields)
    ensure
      ticket_fields.destroy
    end
  end

  context 'when account in multi workspace mode and and default workspace visibility is false' do
    it 'returns template params without workspace field' do
      add_new_user(@account).make_current
      @primary_ws.make_current
      @account.clear_ticket_fields_from_cache
      ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: false)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      simple_view_obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: params)
      expect(simple_view_obj.send(:template_params).dig(:ticket_fields)).not_to include(ticket_fields)
    ensure
      ticket_fields.destroy
    end
  end

  context 'when payload type is shortcut' do
    it "query_text should be nil" do
      requester = add_new_user(@account)
      requester.make_current
      raise_ticket = ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: { action_block: { payload_type: 'shortcut' } })
      expect(raise_ticket.send(:query_text)).to eq(nil)
    end
  end

  let(:simple_view) { described_class.new(params: params) }
  describe '#default_template_params' do
    context 'when parent_message_ts is present' do
      it 'returns parent_message_ts as ts' do
        allow(simple_view).to receive(:parent_message_ts).and_return('123456')
        expect(simple_view.send(:default_template_params)[:ts]).to eq('123456')
      end
    end

    context 'when parent_message_ts is not present' do
      it 'returns private_metadata ts as ts' do
        allow(simple_view).to receive(:parent_message_ts).and_return(nil)
        allow(simple_view).to receive(:private_metadata).and_return({ 'ts' => '654321' })
        expect(simple_view.send(:default_template_params)[:ts]).to eq('654321')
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
  end

  describe '#conversation_id' do
    let(:params) { { 'action_block' => { 'payload' => { 'actions' => [] } } } }
    let(:instance) { described_class.new(params: params) }

    context 'when value is nil' do
      it 'returns nil' do
        expect(instance.send(:conversation_id)).to be_nil
      end
    end
  end

  describe '#message_action_query_text' do
    let(:params) { { 'action_block' => { 'payload' => { 'message' => { 'blocks' => [{ 'elements' => [{ 'elements' => [{ 'type' => 'text', 'text' => 'Final text' }] }] }] } } } } }
    let(:instance) { described_class.new(params: params) }

    context 'when all keys and indices are present' do
      it 'returns the expected text' do
        expect(instance.send(:message_action_query_text)).to eq('Final text')
      end
    end
  end

  describe '#messages_with_warnings' do
    let(:instance)       { described_class.new(params: {}) }
    let(:base_messages)  { { 'conversation_summary' => 'foo', 'subject' => 'bar' } }
    let(:translated_msg) { 'Slack attachment limit exceeded' }

    before do
      instance.instance_variable_set(:@account, nil)
      allow(instance).to receive(:messages).and_return(base_messages)
      allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(true)
      allow(I18n).to receive(:t).with('answer_bot.templates.attachment_size_warning', channel: 'Slack').and_return(translated_msg)
    end

    it 'merges attachment_warning when multi‑modal support is enabled' do
      expect(instance.send(:messages_with_warnings)).to eq(base_messages.merge(attachment_warning: translated_msg))
    end
  end
end
