# frozen_string_literal: true
require 'rspec'
RSpec.describe ServiceBot::Msteams::CollaborationThreadMessageWorker do

  context 'when the worker is enqueued' do
    before_all do
      @account.make_current
    end

    it 'should send the message to MS teams' do
      params = { thread_id: 123, thread_url: 'dummy_url.com', context: 'tickets', context_id: 12, initiator_email: @agent.email }
      allow(@account.users).to receive(:find_by).and_return(@agent)
      @method_call_received = false
      allow_any_instance_of(ServiceBot::Collaboration::SendThreadMessage).to receive(:call) do
        @method_call_received = true
      end
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(ServiceBot::Msteams::CollaborationThreadMessageWorker, params) }
      expect(@method_call_received).to be_truthy
      Sidekiq::Worker.clear_all
    end
  end
end
