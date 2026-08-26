# frozen_string_literal: true

require 'spec_helper'
require_relative '../payload_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::GreetUser do
  include PayloadHelper
  describe '#call' do
    it 'posts greet message to channel' do
      @agent.make_current
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::GreetUser.new(params: static_action_params(action: 'greeting_with_educate_user'))
      expect(static_actions.send(:payload).with_indifferent_access).to eq(greet_user_response)
      static_actions.call
    end
  end

  def greet_user_response
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: I18n.t('answer_bot.templates.type_your_query'),
          blocks: [
            {
              type: 'section',
              text: {
                type: 'mrkdwn',
                text: I18n.t('answer_bot.templates.type_your_query')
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
end
