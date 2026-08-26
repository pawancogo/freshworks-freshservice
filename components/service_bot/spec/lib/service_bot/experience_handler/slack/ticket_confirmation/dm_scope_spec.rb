# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope, type: :service do
  include TicketHelper

  def params(ask_feedback:, parent_thread_id: nil, ext_channel_id: nil)
    private_metadata = parent_thread_id ? { "action_id": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP", "group_id": 7839866231326582371, "parent_thread_id": "1628573950.001500", "trace_id": nil, "query_text": " printer issues", "ask_feedback": ask_feedback, 'ts': 123, 'external_group_id': 'S', 'ext_channel_id': ext_channel_id }.to_json :
                         { "action_id": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP", "group_id": 7839866231326582371, "trace_id": nil, "query_text": " printer issues", "ask_feedback": ask_feedback }.to_json
    { user_email: @agent.email,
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
          "view": { "privateMetadata": private_metadata },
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

  context 'when conversational_support_enabled? is disabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
    end

    it 'Calls hooks api, post message api, confirmationMessage api' do
      # stub
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow(ServiceBot::Actions::ConfirmationMessage).to receive(:new).and_return(double('ConfirmationMessage', call: 'success'))
      allow(ServiceBot::Slack::AskFeedback).to receive(:new).and_return(double('AskFeedback', call: 'success'))
      # stub

      expect(ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: true)).call).to eq('success')
    end

    it 'does not call ask feedback class when ask_feedback flag is false' do
      @agent.make_current
      # stub
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow(ServiceBot::Actions::ConfirmationMessage).to receive(:new).and_return(double('ConfirmationMessage', call: 'success'))

      # stub
      dm_scope = ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: false))
      expect(dm_scope.send(:ask_feedback)).to be_nil
      dm_scope.call
    end
  end

  context 'when conversational_support_enabled? is enabled' do
    before do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    end

    context 'when context switch is not done' do
      it 'post ticket confirmation message only once in DM' do
        ticket = create_ticket(ticket_type: 'Service Request')
        @agent.make_current
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: false).merge(ticket_id: ticket.display_id)).call
      end

      it 'ticket confirmation message has URL of the slack home tab' do
        ticket = create_ticket({ ticket_type: 'Service Request', subject: 'this is a sample subject for the ticket' })
        @agent.make_current
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        ticket_confirmation = ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: false).merge(ticket_id: ticket.display_id))
        ticket_confirmation.call
        expect(ticket_confirmation.send(:message)).to eq(I18n.t("answer_bot.slack.ticket_confirmation", ticket_url: "<https://localhost.freshgenie.com/support/tickets/#{ticket.display_id}|##{ticket.human_display_id} (#{ticket.subject.truncate(25)})>"))
      end
    end

    context 'when context switch is done from GROUP scope' do
      it 'post ticket confirmation message twice, once in DM and once in Channel' do
        ticket = create_ticket(ticket_type: 'Service Request')
        @agent.make_current
        ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '123', scope: 'group_scope', meta: { realm_channel_id: 'realm_channel_id' })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: false, parent_thread_id: '1234.4567').merge(ticket_id: ticket.display_id)).call
      end

      it 'post admission_tickets emoji when ticket is resolved twice, once in DM and once in Channel' do
        ticket = create_ticket(ticket_type: 'Service Request')
        @agent.make_current
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: true))
        ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '123', scope: 'group_scope', meta: { realm_channel_id: 'realm_channel_id' })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: false, parent_thread_id: '1234.4567', ext_channel_id: '12345').merge(ticket_id: ticket.display_id)).call
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to have_received(:new).with(params: {slack_channel_id: "12345", parent_thread_id: "1628573950.001500", workspace_id: "T029NCQJDAA"}, emoji_name: 'admission_tickets')
      end

      it 'post admission_tickets emoji when ticket is resolved one in DM and one in Channel when multi workspace is enabled' do
        ticket = create_ticket(ticket_type: 'Service Request')
        @agent.make_current
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: true))
        ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '123', scope: 'group_scope', meta: { realm_channel_id: 'realm_channel_id' })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params(ask_feedback: false, parent_thread_id: '1234.4567', ext_channel_id: '12345').merge(ticket_id: ticket.display_id)).call
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to have_received(:new).with(params: {slack_channel_id: "12345", parent_thread_id: "1628573950.001500", workspace_id: "T029NCQJDAA"}, emoji_name: 'admission_tickets')
      end
    end
  end

  let(:ticket) { create_ticket(ticket_type: 'Service Request') }
  let(:dm_scope) { described_class.new(payload: params(ask_feedback: false, parent_thread_id: '1234.4567').merge(ticket_id: ticket.display_id)) }

  context 'when dm_thread_support? is true' do
    it 'calls post_ticket_sync_message_in_dm_thread' do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      dm_scope.call
      expect(ServiceBot::Actions::PostMessage).to have_received(:new).thrice
    end

    context 'when thread id is missing' do
      it 'does not save thread id' do
        @agent.make_current
        params = params(ask_feedback: false).merge(ticket_id: ticket.display_id)
        dm_scope = ServiceBot::ExperienceHandler::Slack::TicketConfirmation::DmScope.new(payload: params)
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        dm_scope.call
        expect(ServicebotThread.all.size).to eq(0)

      end
    end

    it 'saves slack thread id of the ticket ' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      expect(dm_scope.send(:save_thread_id).persisted?).to be true
    end
  end

  context 'when dm_thread_support? is false' do
    it 'skips posting post_ticket_sync_message_in_dm_thread' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
      expect(dm_scope).not_to receive(:post_ticket_conversation_message_in_thread)
      dm_scope.call
      expect(dm_scope.send(:ticket_reference_id, 'dm')[:reference_id]).to eq(nil)
    end
  end
end
