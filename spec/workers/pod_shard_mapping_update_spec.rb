# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PodShardMappingUpdate, type: :worker do
  let(:args) { { target_method: :set_shard_mapping_for_pods, domain: 'test.example.com' } }

  describe '#perform' do
    it 'calls Fdadmin::ApiCalls.connect_main_pod with the provided args' do
      expect(Fdadmin::ApiCalls).to receive(:connect_main_pod).with(args)
      described_class.new.perform(args)
    end
  end

  describe '.sidekiq_retries_exhausted' do
    let(:msg) { { 'args' => args } }
    let(:exp) { StandardError.new('Test error') }

    it 'calls notify_on_retries_exhausted with the correct parameters' do
      expect(described_class).to receive(:notify_on_retries_exhausted).with(
        'PodShardMappingUpdate retries exhausted',
        args.inspect
      )
      described_class.sidekiq_retries_exhausted(msg, exp)
    end
  end
end
