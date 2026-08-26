# frozen_string_literal: true

require 'rails_helper'

module WorkflowService
  RSpec.describe OrchestrationCacheUpdater, type: :worker do
    let(:service_instance) { instance_double(WorkflowService::CacheUpdateService) }

    before do
      allow(WorkflowService::CacheUpdateService).to receive(:new).and_return(service_instance)
      allow(service_instance).to receive(:perform)
    end

    describe '#perform' do
      it 'calls CacheUpdateService#perform with given arguments' do
        args = { key1: 'value1' }
        described_class.new.perform(args)
        expect(service_instance).to have_received(:perform).with(args)
      end
    end

    describe '.enqueue' do
      it 'enqueues the OrchestrationCacheUpdater worker with the correct arguments' do
        args = { key1: 'value1', key2: 'value2' }
        expect(SidekiqWorker).to receive(:enqueue).with(WorkflowService::OrchestrationCacheUpdater, args)
        described_class.enqueue(args)
      end
    end
  end
end
