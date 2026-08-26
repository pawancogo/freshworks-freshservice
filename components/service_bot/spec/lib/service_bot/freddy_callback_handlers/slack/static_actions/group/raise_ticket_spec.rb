# frozen_string_literal: true

require 'spec_helper'
require_relative '../payload_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket do
  include PayloadHelper
  describe '#call' do
    it 'posts raise ticket message to channel' do
      @agent.make_current
      raise_a_ticket_payload = { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "text" => "Raise a Ticket", "blocks" => [{ "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => "Raise a Ticket", "emoji" => true }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326657855,\"parent_thread_id\":\"1671093826.779729\",\"trace_id\":\"1671084021.359989\",\"query_text\":\"show my tickets\",\"is_helpful\":false,\"conversation_id\":\"2cb0710b-8118-4e78-b7fa-be9a53031c7b\",\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1671093826.779729", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326657855 }
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: raise_a_ticket_payload).once
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket.new(params: static_action_params(action: 'raise_incident'))
      expect(static_actions.send(:message_payload).with_indifferent_access).to eq(message_response)
      expect(static_actions.send(:raise_a_ticket_payload).with_indifferent_access).to eq(raise_ticket_button_response)
      static_actions.call
    end

    it 'posts raise ticket message, raise ticket button payload successfully to channels' do
      Sidekiq::Testing.inline! do
        @agent.make_current
        save_count = 0
        allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
          save_count = save_count + 1
        end
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket.new(params: static_action_params(action: 'raise_incident'))
        static_actions.call
        expect(save_count).to eq(2)
      end
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post message' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket.new(params: static_action_params(action: 'raise_incident'))
        expect(static_actions).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: anything).once
        static_actions.call
      end
    end
  end

  def message_response
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: I18n.t('answer_bot.report_incident_default'),
          blocks: [
            {
              type: 'section',
              text: {
                type: 'mrkdwn',
                text: I18n.t('answer_bot.report_incident_default')
              }
            }
          ]
        }
      },
      realm: 'slack',
      realm_thread_id: "1671093826.779729",
      realm_workspace_id: 'ABCD1234',
      reference_id: nil,
      group_id: 7839866231326657855
    }.with_indifferent_access
  end

  def raise_ticket_button_response
    { "body" => { "SLACK" => { "text" => "Raise a Ticket", "blocks" => [{ "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => "Raise a Ticket", "emoji" => true }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326657855,\"parent_thread_id\":\"1671093826.779729\",\"trace_id\":\"1671084021.359989\",\"query_text\":\"show my tickets\",\"is_helpful\":false,\"conversation_id\":\"2cb0710b-8118-4e78-b7fa-be9a53031c7b\",\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, "group_id" => 7839866231326657855, "is_markdown" => false, "realm" => "slack", "realm_thread_id" => "1671093826.779729", 'realm_workspace_id' => 'ABCD1234', "reference_id" => nil, "visible_to" => User.current.email }.with_indifferent_access
  end
end
