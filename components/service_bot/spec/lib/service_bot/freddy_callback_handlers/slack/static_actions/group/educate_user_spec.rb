# frozen_string_literal: true
require 'spec_helper'
require_relative '../payload_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser do
  include PayloadHelper
  describe '#call' do
    it 'posts educate message to channel' do
      @agent.make_current
      allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
      static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser.new(params: static_action_params(action: 'educate_user'))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: educate_user_response).and_return(double('PostMessage', call: 'success'))
      expect(static_actions.send(:payload)).to eq(educate_user_response)
      static_actions.call
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post message' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser.new(params: static_action_params(action: 'educate_user'))
        expect(static_actions).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        static_actions.call
      end
    end
  end

  def educate_user_response
    {
      is_markdown: false,
      body: {
        "SLACK" => {
          "text" => I18n.t('answer_bot.slack.educate_user_in_channel',  user_name: User.current.name ),
          "blocks" => [
            {
              "type" => 'section',
              "text" => {
                "type" => 'mrkdwn',
                "text" => I18n.t('answer_bot.slack.educate_user_in_channel',  user_name: User.current.name )
              }
            }
          ]
        }
      },
      realm: 'slack',
      realm_thread_id: "1671093826.779729",
      realm_workspace_id: 'ABCD1234',
      group_id: 7839866231326657855,
      reference_id: nil
    }
  end
end
