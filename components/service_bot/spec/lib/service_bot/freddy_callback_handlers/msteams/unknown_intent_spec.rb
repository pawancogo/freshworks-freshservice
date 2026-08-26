# frozen_string_literal: true

require 'spec_helper'
require_relative '../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent do
  include UnknownIntentParamsHelpers

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  describe 'unknown_intent' do
    context 'when account is in lower plan' do
      it 'calls lower plan unknown intent handler' do
        input_params = payload(intent: 'unknown', nlu_intent: 'unknown')
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::LowerPlanHandler).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
      end
    end

    context 'when account is not in lower plan' do
      context 'when account is in v2' do
        it 'calls v2 unknown intent handler' do
          allow_any_instance_of(ServiceBot::Msteams::CurrentTenant).to receive(:msteams_v2_account?).and_return(true)
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
          input_params = payload(intent: 'unknown', nlu_intent: 'unknown')
          expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:call).once
          ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
        end
      end

      context 'when va_summarize is disabled ' do
        context 'when message is not from parent thread' do
          context 'when account is in v1' do
            it 'calls v1 unknown intent handler' do
              allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
              allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
              allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
              input_params = payload(intent: 'unknown', nlu_intent: 'unknown')
              allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V1UnknownIntentHandler).to receive(:new).and_return(double('V1UnknownIntentHandler', call: [])).once
              ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
            end
          end
        end
      end

      context 'when event is message_received from MS teams channel' do
        context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
          it 'should call v2 unknown intent handler' do
            allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
            allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
            allow_any_instance_of(ServiceBot::Msteams::CurrentTenant).to receive(:msteams_v2_account?).and_return(true)
            allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
            input_params = payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION')
            input_params[:channel_context][:scope] = 'GROUP'
            input_params[:channel_context][:event_type] = 'message_received'
            allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:new).and_return(double('V2UnknownIntentHandler', call: [])).once
            ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
          end
        end
      end

      context 'when event is message_received from MS teams channel' do
        context 'when status is not FOLLOWUP_FOR_INTENT_DETECTION' do
          context 'when message is from parent thread' do
            it 'skips posting message to msteams channel' do
              allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
              allow_any_instance_of(ServiceBot::Msteams::CurrentTenant).to receive(:msteams_v2_account?).and_return(true)
              allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
              input_params = payload(intent: 'unknown', nlu_intent: 'unknown', status: 'error')
              input_params[:channel_context][:scope] = 'GROUP'
              input_params[:channel_context][:event_type] = 'message_received'
              input_params[:channel_context][:channel_message_id] = '123'
              input_params[:channel_context][:channel_thread_id] = '123'
              allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:new).and_return(double('V2UnknownIntentHandler', call: [])).never
              ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
            end
          end
        end
      end
    end

    context 'when scope is GROUP' do
      context 'when status is QUERY_BY_OTHER_USER' do
        it 'drops the message' do
          input_params = payload(intent: 'unknown', nlu_intent: 'unknown', status: 'QUERY_BY_OTHER_USER')
          input_params[:channel_context][:scope] = 'GROUP'
          allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:new).never
          ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
        end
      end

      context 'when status is NO_CONVERSATION_FOUND' do
        it 'drops the message' do
          input_params = payload(intent: 'unknown', nlu_intent: 'unknown', status: 'NO_CONVERSATION_FOUND')
          input_params[:channel_context][:scope] = 'GROUP'
          allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:new).never
          ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
        end
      end

      context 'when status is ATTACHMENT_NOT_SUPPORTED' do
        it 'drops the message' do
          allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(ServiceBot::Msteams::CurrentTenant).to receive(:msteams_v2_account?).and_return(true)
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
          input_params = payload(intent: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_NOT_SUPPORTED')
          input_params[:channel_context][:scope] = 'GROUP'
          input_params[:channel_context][:event_type] = 'message_received'
          allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:new).never
          ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
        end
      end
    end

    context 'when scope is DM' do
      context 'when status is QUERY_BY_OTHER_USER' do
        it 'calls V2 unknown intent handler' do
          allow_any_instance_of(ServiceBot::Msteams::CurrentTenant).to receive(:msteams_v2_account?).and_return(true)
          input_params = payload(intent: 'unknown', nlu_intent: 'unknown', status: 'QUERY_BY_OTHER_USER')
          allow(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler).to receive(:new).and_return(double('V2UnknownIntentHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: input_params).call
        end
      end
    end
  end
end
