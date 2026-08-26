# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::EducateUser::Group do
  include StaticActionsIntentPayloadHelper

  let(:educate_user_group) { described_class }

  context 'when action is educate user and user is admin' do
    it 'return messages for admin' do
      @agent.make_current
      static_action = educate_user_group.new(params: payload(action: 'educate_user', scope: 'GROUP'))
      static_action.call
      expect(static_action.send(:template_values)).to eq([:greeting_message_group, :mention_bot_message, :my_ticket_message, :fetch_ticket_message, :associate_message, :dissociate_message, :reassociate_message, :help_message])
    end
  end

  context 'when action is educate user and user is agent' do
    it 'return messages for agent' do
      add_new_user(@account).make_current
      static_action = educate_user_group.new(params: payload(action: 'educate_user', scope: 'GROUP'))
      static_action.call
      expect(static_action.send(:template_values)).to eq([:greeting_message_group, :mention_bot_message, :my_ticket_message, :fetch_ticket_message, :help_message])
    end
  end
end
