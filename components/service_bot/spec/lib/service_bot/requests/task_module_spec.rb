# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Requests::TaskModule do
  include Catalog::ItemHelper

  def construct_incident_info_params
    {
      'trace_id': '28a3fc04-a2a4-4a83-a0a2-3e2102d02783',
      'account_id': @account.id,
      'is_helpful': false,
      'query_text': 'summa issues',
      'task_action': 'construct_incident_info',
      'type': 'task/fetch',
      'teamsPayload': {
        'trace_id': '7eb2f31b-f48a-4015-8cb2-edefa40d0b69',
        'account_id': @account.id,
        'is_helpful': false,
        'query_text': 'summa issues',
        'task_action': 'construct_incident_info',
        'type': 'task/fetch'
      },
      'meta': {
        'emailId': @agent.email
      },
      'emailId': @agent.email,
      'event': 'TASKS'
    }.with_indifferent_access
  end

  def construct_incident_form_params
    {
      'account_id': @account.id,
      'task_action': 'construct_incident_form',
      'requester': @agent.email,
      'subject': 'summa issues',
      'trace_id': '7eb2f31b-f48a-4015-8cb2-edefa40d0b69',
      'is_helpful': false,
      'teamsPayload': {
        'account_id': @account.id,
        'task_action': 'construct_incident_form',
        'requester': @agent.email,
        'subject': 'temp issues',
        'trace_id': '7eb2f31b-f48a-4015-8cb2-edefa40d0b69'
      },
      'meta': {
        'emailId': @agent.email
      },
      'emailId': @agent.email,
      'event': 'TASKS'
    }.with_indifferent_access
  end

  def raise_incident_params
    {
      'is_helpful': false,
      'trace_id': '28a3fc04-a2a4-4a83-a0a2-3e2102d02783',
      'task_action': 'raise_incident',
      'account_id': @account.id,
      'requester': @agent.email,
      'subject': 'summa issues',
      'description': 'test',
      'status': '2',
      'priority': '1',
      'teamsPayload': {
        'task_action': 'raise_incident',
        'account_id': 610000826,
        'requester': @agent.email,
        'subject': 'summa issues',
        'description': 'test',
        'status': '2',
        'priority': '1'
      },
      'meta': {
        'emailId': @agent.email
      },
      'emailId': @agent.email,
      'event': 'TASKS'
    }.with_indifferent_access
  end

  def place_sr_order_payload(sr_item_id)
    { "task_action" => "place_sr_order", "display_id" => sr_item_id, "account_id" => @account.id, "trace_id" => "75b81af0-1f45-4e9b-b434-c5a7fb272be2", "requester_email" => User.current.email, "teamsPayload" => { "task_action" => "place_sr_order", "display_id" => sr_item_id, "account_id" => @account.id, "trace_id" => "75b81af0-1f45-4e9b-b434-c5a7fb272be2", "requester_email" => User.current.email }, "meta" => { "emailId" => User.current.email, "accountId" => @account.id }, "emailId" => User.current.email, "event" => "TASKS", "subdomain" => "channel-us" }
  end

  def expected_sr_order_payload
    {"taskType" => "continue", "type" => "ADAPTIVE CARD", "meta" => {"width" => "small"}, "template" => {"type" => "AdaptiveCard", "body" => [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "${message}", "weight" => "Bolder", "wrap" => true}]}, {"type" => "Container", "$when" => "${$root.show_button == true}", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "${$root.raise_a_ticket}", "data" => {"msteams" => {"type" => "task/fetch"}, "account_id" => "${$root.feedback_meta.account_id}",  "conversation_id" => "${$root.feedback_meta.conversation_id}", "query_text" => "${$root.feedback_meta.query_text}", "trace_id" => "${$root.feedback_meta.trace_id}", "task_action" => "open_ticket_form", "is_helpful" => "${$root.feedback_meta.is_helpful}"}}]}]}], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => {"width" => "Full"}}, "values" => {"account_domain" => "https://#{Account.current.main_portal.host}", "message" => "#{I18n.t("answer_bot.templates.sr_created")}", "translations" => nil}}
  end

  describe '#process_req' do
    context 'when action is construct_incident_info' do
      it 'responds with the incident info Task Module' do
        @agent.make_current
        @account.main_portal.make_current
        expect(ServiceBot::Requests::TaskModule.new(construct_incident_info_params).process_req.keys).to eq(%w(taskType type meta template values))
      end
    end
    context 'when action is construct_incident_form' do
      it 'responds with the incident form Task Module' do
        @agent.make_current
        @account.main_portal.make_current
        expect(ServiceBot::Requests::TaskModule.new(construct_incident_form_params).process_req.keys).to eq(%w(taskType type meta template values))
      end
    end
    context 'when action is raise_incident' do
      it 'responds with the incident form Task Module' do
        @agent.make_current
        @account.main_portal.make_current
        expect(ServiceBot::Requests::TaskModule.new(raise_incident_params).process_req.keys).to eq(%w(taskType type meta template values))
      end
    end

    context 'when msteams account is v2 ' do
      context 'when action is place_sr_order' do
        context 'when chatgpt is enabled' do
          it "sends the conversational message to user" do
            @agent.make_current
            @account.main_portal.make_current
            allow_any_instance_of(ServiceBot::Helpers::SrActionsHelper).to receive(:chatgpt_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
            sr_item = create_service_item(create_service_category.id)
            expect_any_instance_of(ServiceBot::Msteams::SrCreatedMessage).to receive(:call)
            ServiceBot::Requests::TaskModule.new(place_sr_order_payload(sr_item.id)).process_req
          end
        end

        context 'when chatgpt is not enabled' do
          it 'invokes v2 ticket update notification' do
            @agent.make_current
            @account.main_portal.make_current
            allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
            expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
            sr_item = create_service_item(create_service_category.id)
            expect(ServiceBot::Requests::TaskModule.new(place_sr_order_payload(sr_item.id)).process_req).to eq(expected_sr_order_payload)
          end
        end
      end
    end

    context 'when msteams account is v2 ' do
      context 'when action is place_sr_order' do
        it 'invokes v2 ticket update notification' do
          @agent.make_current
          @account.main_portal.make_current
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
          sr_item = create_service_item(create_service_category.id)
          expect(ServiceBot::Requests::TaskModule.new(place_sr_order_payload(sr_item.id)).process_req).to eq(expected_sr_order_payload)
        end
      end
    end

    context 'when msteams account is v1 ' do
      context 'when action is place_sr_order' do
        it 'invokes v2 ticket update notification' do
          @agent.make_current
          @account.main_portal.make_current
          sr_item = create_service_item(create_service_category.id)
          expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).never
          expect(ServiceBot::Requests::TaskModule.new(place_sr_order_payload(sr_item.id)).process_req.keys).to eq(%w(taskType type meta template values))
        end
      end
    end
  end
end
