# frozen_string_literal: true

require 'spec_helper'

describe Ocs::Worker::UpdateWorkspace do
  include TicketHelper

  let(:account) do
    @account.make_current
  end

  let(:args) do
    { workspace_id: Faker::Number.between(from: 2, to: 10), workspace_name: Faker::Name.name, account_id: @account.id, operation_type: 'update' }
  end

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'actions in queue' do
    it { is_expected.to be_processed_in :ocs_sync }

    it { is_expected.to be_retryable 1 }

    it 'should be present in queue to update workspace' do
      Sidekiq::Worker.clear_all
      SidekiqWorker.enqueue(described_class, args)
      job = Sidekiq::Queues.jobs_by_queue['oncall_management_low'].detect { |i| i['class'].eql?(described_class.to_s) }
      expect(job).to be_present
    end
  end
end
