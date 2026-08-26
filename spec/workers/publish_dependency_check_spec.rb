# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PublishDependencyCheck, type: :worker do

  let(:worker) { described_class.new }

  describe '#push_to_fresh_pipe' do
    let(:payload) do
      {
        some_key: 'value',
        requeue_count: 2,
        check_publish_dependency: true,
        dependency_retry_delay: 30
      }
    end

    it 'removes retry-related keys and enqueues to FreshPipe' do
      cleaned_payload = { some_key: 'value' }
      expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, cleaned_payload)
      worker.send(:push_to_fresh_pipe, payload)
    end
  end

  describe '#re_queue_job' do
    let(:original_payload) do
      {
        params: { class_name: 'MyModel' },
        requeue_count: 1,
        dependency_retry_delay: 45
      }
    end

    it 're-enqueues the job with incremented requeue_count and delay' do
      expected_payload = original_payload.merge(requeue_count: 2)
      expect(SidekiqWorker).to receive(:enqueue_in).with(45.seconds, PublishDependencyCheck, expected_payload)
      worker.send(:re_queue_job, original_payload)
    end

    it 'defaults to 60 seconds if no delay is provided' do
      payload = original_payload.except(:dependency_retry_delay)
      expect(SidekiqWorker).to receive(:enqueue_in).with(60.seconds, PublishDependencyCheck, payload.merge(requeue_count: 2))
      worker.send(:re_queue_job, payload)
    end
  end

end
