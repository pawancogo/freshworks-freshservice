# frozen_string_literal: true

require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group do
  include PayloadHelper
  before { @agent.make_current }
  describe '#call' do
    context 'when static action is educate_user' do
      it 'calls educate user handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser).to receive(:call).and_return('educate_user')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params(action: 'educate_user')).call).to eq('educate_user')
      end
    end

    context 'when static action is greeting_with_educate_user' do
      it 'calls greet user handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::GreetUser).to receive(:call).and_return('greeting_with_educate_user')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params(action: 'greeting_with_educate_user')).call).to eq('greeting_with_educate_user')
      end
    end

    context 'when static action is raise_incident' do
      it 'calls raise ticket handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket).to receive(:call).and_return('report_incident')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params(action: 'report_incident')).call).to eq('report_incident')
      end
    end

    context 'when static action is show_my_tickets' do
      it 'calls default handler' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default).to receive(:call).and_return('homepage')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params).call).to eq('homepage')
      end
    end

    context 'when event_type is message_received' do
      it 'skips posting message to slack' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).not_to receive(:call)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params(event_type: 'message_received', action: 'educate_user')).call).to eq(nil)
      end

      context 'when mee_slack_group_streaming is enabled' do
        it 'calls handler even on message_received' do
          @agent.make_current
          allow(Account.current).to receive(:mee_slack_group_streaming?).and_return(true)
          expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::EducateUser).to receive(:call).and_return('educate_user')
          expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params(event_type: 'message_received', action: 'educate_user')).call).to eq('educate_user')
        end
      end
    end

    context 'when pre filled incident forms feature is enabled' do
      it 'pre fills the ticket form in the modal' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket).to receive(:call).and_return('report_incident')
        expect(ServiceBot::Freddy::ConvSummary).to receive(:new).once.and_call_original
        expect(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group.new(params: static_action_params(action: 'report_incident')).call).to eq('report_incident')
      end
    end
  end
end
