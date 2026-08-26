# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope do
  include TicketHelper

  def params(ask_feedback: true)
    {
      user_email: @agent[:email],
      ticket_id: ticket[:display_id],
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
          "view": { "privateMetadata": "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1628573950.001500\",\"trace_id\":null,\"external_group_id\":\"1628573950.001500\",\"query_text\":\" printer issues\",\"ask_feedback\":#{ask_feedback}}" },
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

  def ticket
    Account.current.tickets.last
  end

  before { @agent.make_current }
  it 'Calls hooks api, post message api, confirmationMessage api' do
    @agent.make_current
    go_to_app_payload = { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Here is the ticket for your reference - <https://localhost.freshgenie.com/support/tickets/#{ticket.display_id}| [#{ticket.human_display_id}]> \n\n You can go to the servicebot app to see the details." } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Go to app" }, "url" => "slack://app?&id=A01C7D95XFY&tab=messages" }] }] } }, realm: "slack", realm_thread_id: "1628573950.001500", realm_workspace_id: "T029NCQJDAA", reference_id: nil, group_id: 7839866231326582371 }
    allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
    allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
    allow_any_instance_of(ServiceBot::Actions::HooksPayloadFactory).to receive(:call).and_return('success')
    allow_any_instance_of(ServiceBot::Actions::ConfirmationMessage).to receive(:call).and_return('success')
    expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_payload).once
    ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope.new(payload: params).call
  end

  it 'posts ticket creation card in DM, ticket creation confirmation message in Group, ask feedback payload in DM, go to app button successfully to channels' do
    Sidekiq::Testing.inline! do
      @agent.make_current
      save_count = 0
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
        save_count = save_count + 1
      end
      allow_any_instance_of(ServiceBot::Slack::AskFeedback).to receive(:valid_trace?).and_return(true)
      allow_any_instance_of(ServiceBot::Actions::HooksPayloadFactory).to receive(:call).and_return('success')
      ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope.new(payload: params).call
      expect(save_count).to eq(5)
    end
  end

  context 'when ticket creation is successful' do
    it 'Calls post message api' do
      allow_any_instance_of(ServiceBot::Slack::AskFeedback).to receive(:valid_trace?).and_return(true)
      save_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
        save_count = save_count + 1
      end
      ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope.new(payload: params).call
      expect(save_count).to eq(4)
    end
  end

  context 'when ask_feedback flag is false' do
    it 'feedback form is not posted to slack' do
      expect_any_instance_of(ServiceBot::Slack::AskFeedback).to receive(:call).never
      ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope.new(payload: params(ask_feedback: false)).call
    end
  end

  context 'when slack_dm_thread_support? is enabled' do
    it 'saves threads id' do
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
      @agent.make_current
      obj = ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope.new(payload: params)
      obj.call
      expect(ServicebotThread.all.size).to eq(1)
    end
  end
end
