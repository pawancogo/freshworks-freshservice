# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Requests::ActionHandler::AskFeedback do
  def params
    {'task_action' => 'raise_incident', 'account_id' => @account.id, 'trace_id' => '9e0f6e21-2b73-47c0-88d6-1b2924223563', 'is_helpful' => false, 'requester' => 'sample@freshservice.com', 'subject' => 'test', 'description' => '[Card]', 'status' => '2', 'priority' => '1', 'teamsPayload' => {'ask_feedback' => true, 'task_action' => 'raise_incident', 'account_id' => Account.current.id, 'trace_id' => '9e0f6e21-2b73-47c0-88d6-1b2924223563', 'is_helpful' => false, 'requester' => 'sample@freshservice.com', 'subject' => 'test', 'description' => '[Card]', 'status' => '2', 'priority' => '1'}, 'meta' => {'emailId' => 'sample@freshservice.com', 'accountId' => @account.id}, 'emailId' => 'sample@freshservice.com', 'event' => 'TASKS', 'subdomain' => 'channel-us', 'format' => 'json', 'controller' => 'answer_bot/channel', 'action' => 'message'}
  end

  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  describe '#call' do
    context 'when trace_id is valid' do
      it 'calls PostMessage' do
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(true)
        allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
        post_message_double = instance_double("ServiceBot::Actions::V1::PostMessage")
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(post_message_double)
        allow(post_message_double).to receive(:call).and_return('success')
        expect(ServiceBot::Requests::ActionHandler::AskFeedback.new(params: params).call).to eq('success')
      end
    end
    context 'when trace_id is invalid' do
      it 'returns immediately' do
        allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(false)
        expect(ServiceBot::Requests::ActionHandler::AskFeedback.new(params: params).call).to be_nil
      end
    end
  end
end
