# frozen_string_literal: true

require 'spec_helper'
require_relative '../payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser, type: :controller do
  include GchatStaticActionsPayloadHelper

  describe '#call' do
    it 'posts educate message to channel via PostMessage' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
        instance_double(ServiceBot::Actions::MessagePayloadFactory, channel_payload: { realm: 'gchat', group_id: '33000005005' })
      )

      static_actions = described_class.new(params: static_action_params(action: 'educate_user'))
      expect(static_actions.call).to eq('success')

      expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: hash_including(realm: 'gchat', group_id: '33000005005'))
    end

    it 'builds payload with gchat_educate_user template and quick-action parameter values' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      static_actions = described_class.new(params: static_action_params(action: 'educate_user'))
      static_actions.call

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(channel_type: 'gchat', group_id: '33000005005'),
        template: :gchat_educate_user,
        template_params: hash_including(
          :gchat_my_open_tickets_action_parameter_value,
          :gchat_my_approvals_action_parameter_value
        )
      )
    end

    context 'when action is greeting_with_educate_user' do
      it 'uses the same EducateUser handler and gchat_educate_user template' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        described_class.new(params: static_action_params(action: 'greeting_with_educate_user')).call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: :gchat_educate_user,
          template_params: hash_including(
            :gchat_my_open_tickets_action_parameter_value,
            :gchat_my_approvals_action_parameter_value
          )
        )
      end
    end
  end
end
