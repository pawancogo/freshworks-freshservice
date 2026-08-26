# frozen_string_literal: true
require 'spec_helper'
require_relative '../payload_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default do
  include PayloadHelper
  describe '#call' do
    it 'posts go to home tab message to channel' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      view_home_tab_button_payload = { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "blocks" => [{ "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Go to home tab" }, "url" => "slack://app?&id=A01C7D95XFY&tab=home" }] }] } }, realm: "slack", realm_thread_id: "1671093826.779729", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326657855 }
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: view_home_tab_button_payload).once
      ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default.new(params: static_action_params).call
    end

    it 'posts ask user to check home tab message, go to app button payload successfully to channels' do
      Sidekiq::Testing.inline! do
        @agent.make_current
        save_count = 0
        allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
          save_count = save_count + 1
        end
        ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default.new(params: static_action_params).call
        expect(save_count).to eq(2)
      end
    end

    it 'responds with ask user to check home tab and redirect button payload' do
      @agent.make_current
      I18n.locale = 'en'
      static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default.new(params: static_action_params)
      expect(static_actions.send(:check_home_tab_payload).with_indifferent_access).to eq(check_home_tab_response)
      expect(static_actions.send(:view_home_tab_button_payload).with_indifferent_access).to eq(view_home_tab_response)
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post message' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default.new(params: static_action_params)
        expect(static_actions).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: anything).once
        static_actions.call
      end
    end
  end

  def check_home_tab_response
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: I18n.t('answer_bot.slack.templates.redirect_to_home_tab'),
          blocks: [
            {
              type: 'section',
              text: {
                type: 'mrkdwn',
                text: I18n.t('answer_bot.slack.templates.redirect_to_home_tab')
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

  def view_home_tab_response
    {
      is_markdown: false,
      visible_to: @agent.email,
      body: {
        SLACK: {
          blocks: [
            {
              type: 'actions',
              elements: [
                {
                  type: 'button',
                  text: {
                    type: 'plain_text',
                    emoji: true,
                    text: I18n.t('common.go_to_home_tab')
                  },
                  url: "slack://app?&id=#{SERVICE_BOT_CONFIG[:slack][:app_id]}&tab=home"
                }
              ]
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
end
