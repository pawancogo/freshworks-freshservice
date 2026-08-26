# frozen_string_literal: true

require 'spec_helper'
require_relative 'payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group, type: :controller do
  include GchatStaticActionsPayloadHelper

  describe '#call' do
    context 'when static action is educate_user' do
      it 'calls educate user handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser).to receive(:call).and_return('educate_user')
        expect(described_class.new(params: static_action_params(action: 'educate_user')).call).to eq('educate_user')
      end
    end

    context 'when static action is greeting_with_educate_user' do
      it 'calls educate user handler (same class as educate_user)' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser).to receive(:call).and_return('greeting_with_educate_user')
        expect(described_class.new(params: static_action_params(action: 'greeting_with_educate_user')).call).to eq('greeting_with_educate_user')
      end
    end

    context 'when static action is report_incident' do
      it 'calls raise ticket handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::RaiseTicket).to receive(:call).and_return('report_incident')
        expect(described_class.new(params: static_action_params(action: 'report_incident')).call).to eq('report_incident')
      end
    end

    context 'when static action is show_my_tickets' do
      it 'calls ContextSwitch handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch).to receive(:call).and_return('context_switch')
        expect(described_class.new(params: static_action_params(action: 'show_my_tickets')).call).to eq('context_switch')
      end
    end

    context 'when static action is show_my_closed_tickets' do
      it 'calls ContextSwitch handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch).to receive(:call).and_return('context_switch')
        expect(described_class.new(params: static_action_params(action: 'show_my_closed_tickets')).call).to eq('context_switch')
      end
    end

    context 'when static action is show_my_pending_tickets' do
      it 'calls ContextSwitch handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch).to receive(:call).and_return('context_switch')
        expect(described_class.new(params: static_action_params(action: 'show_my_pending_tickets')).call).to eq('context_switch')
      end
    end

    context 'when static action is show_my_approvals' do
      it 'calls ContextSwitch handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch).to receive(:call).and_return('context_switch')
        expect(described_class.new(params: static_action_params(action: 'show_my_approvals')).call).to eq('context_switch')
      end
    end

    context 'when static action is show_specific_ticket' do
      it 'calls ContextSwitch handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch).to receive(:call).and_return('context_switch')
        expect(described_class.new(params: static_action_params(action: 'show_specific_ticket')).call).to eq('context_switch')
      end
    end

    context 'when static action is filter_my_tickets' do
      it 'calls ContextSwitch handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch).to receive(:call).and_return('context_switch')
        expect(described_class.new(params: static_action_params(action: 'filter_my_tickets')).call).to eq('context_switch')
      end
    end

    context 'when event_type is message_received' do
      it 'still delegates to the static-action handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser).to receive(:call).and_return('educate_user')
        expect(described_class.new(params: static_action_params(event_type: 'message_received', action: 'educate_user')).call).to eq('educate_user')
      end
    end

    context 'when event_type is app_mention' do
      it 'calls the appropriate handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser).to receive(:call).and_return('educate_user')
        expect(described_class.new(params: static_action_params(event_type: 'app_mention', action: 'educate_user')).call).to eq('educate_user')
      end
    end

    context 'when action is report_incident' do
      it 'calls conv_summary_from_freddy before delegating' do
        allow(User).to receive(:current).and_return(instance_double(User, email: 'sample@freshservice.com'))
        allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
        conv_summary = instance_double(ServiceBot::Freddy::ConvSummary, call: nil)
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).with(params: anything).and_return(conv_summary)
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
        params = static_action_params(action: 'report_incident')

        described_class.new(params: params).call

        expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: params)
        expect(conv_summary).to have_received(:call)
      end
    end
  end
end
