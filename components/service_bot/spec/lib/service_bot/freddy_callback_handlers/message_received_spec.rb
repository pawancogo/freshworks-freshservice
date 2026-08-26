# frozen_string_literal: true
require 'rails_helper'

require_relative 'freddy_params_helpers'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived do
  include FreddyParamsHelpers
  include SolutionsHelper

  context 'when intent_type is supported' do
    context 'when intent type is solution_articles' do
      it 'calls the respective intent handler' do
        # stub
        allow(VirtualAgentConfig).to receive(:supported?).and_return(true)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call).and_return('solution success')
        # stub

        @agent.make_current
        message_received = ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: article_params(visibility: :anyone))
        expect(message_received.call).to eq('solution success')
      end
    end

    context 'when intent type is hybrid' do
      it 'calls the respective hybrid intent handler' do
        # stub
        allow(VirtualAgentConfig).to receive(:supported?).and_return(true)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent).to receive(:call).and_return('solution success')
        # stub

        @agent.make_current
        message_received = ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: hybrid_intent_params)
        expect(message_received.call).to eq('solution success')
      end
    end

    context 'when intent type is static_actions' do
      it 'calls the respective intent handler' do
        # stub
        allow(VirtualAgentConfig).to receive(:supported?).and_return(true)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent).to receive(:call).and_return('static action success')
        # stub
        @agent.make_current
        message_received = ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: static_action_params)
        expect(message_received.call).to eq('static action success')
      end
    end
    context 'when intent type is loading' do
      it 'calls the Loading intent handler' do
        params = ActionController::Parameters.new(
          responses: [{
            message_id: '153ab84e-5d6c-4c57-837b-e1641d5132c4',
            trace_id: '768ca125-e335-4983-902d-f85fbba3f799',
            intent_type: 'loading'
          }]
        )
        allow(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent).to receive(:new).with(params: params).and_return(double('LoadingDouble', call: 'LoadingDouble'))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: params).call).to eq('LoadingDouble')
      end
    end

    context 'when intent_type is solution_articles and multi modal support is enabled' do
      it 'calls the solution articles handler and process the attachment summary' do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        message_received = ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: static_action_params)
        allow(message_received).to receive(:handle_attachment_processing_status).and_call_original
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent).to receive(:call).and_return('static action success')
        result = message_received.call
        expect(result).to eq('static action success')
        expect(message_received).to have_received(:handle_attachment_processing_status)
      end
    end
  end

  describe '#auto_ticket_actions' do
    let(:group_params) do
      article_params(visibility: :anyone).deep_merge(
        channel_context: { scope: 'GROUP' }
      )
    end

    context 'when mee_slack_auto_ticket_creation is enabled and scope is GROUP' do
      it 'calls AutoTicketReplyCreator and GroupThreadTicketCreator' do
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
        auto_reply_creator = double('AutoTicketReplyCreator', call: true)
        group_thread_creator = double('GroupThreadTicketCreator', call: true)
        allow(ServiceBot::Services::AutoTicketReplyCreator).to receive(:new).and_return(auto_reply_creator)
        allow(ServiceBot::Services::GroupThreadTicketCreator).to receive(:new).and_return(group_thread_creator)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call)

        ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: group_params).call

        expect(ServiceBot::Services::AutoTicketReplyCreator).to have_received(:new).with(params: group_params)
        expect(ServiceBot::Services::GroupThreadTicketCreator).to have_received(:new).with(params: group_params)
        expect(auto_reply_creator).to have_received(:call)
        expect(group_thread_creator).to have_received(:call)
      end
    end

    context 'when mee_slack_auto_ticket_creation is disabled' do
      it 'does not call auto ticket services' do
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call)

        expect(ServiceBot::Services::AutoTicketReplyCreator).not_to receive(:new)
        expect(ServiceBot::Services::GroupThreadTicketCreator).not_to receive(:new)

        ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: group_params).call
      end
    end

    context 'when scope is DM instead of GROUP' do
      it 'does not call auto ticket services' do
        dm_params = article_params(visibility: :anyone).deep_merge(
          channel_context: { scope: 'DM' }
        )
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call)

        expect(ServiceBot::Services::AutoTicketReplyCreator).not_to receive(:new)
        expect(ServiceBot::Services::GroupThreadTicketCreator).not_to receive(:new)

        ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived.new(params: dm_params).call
      end
    end
  end
end
