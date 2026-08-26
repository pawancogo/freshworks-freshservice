# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RefreshInlineAttachments, type: :worker do
  let(:args) { { 'account_id' => 1, 'some_param' => 'value' } }
  let(:transform_url_canned_responses_class) { RefreshInlineAttachments::TransformUrlCannedResponses }
  let(:sidekiq_worker) { double('SidekiqWorker') }

  before do
    # Enable testing with Sidekiq, allowing jobs to be enqueued in memory.
    Sidekiq::Testing.fake! do
      allow(SidekiqWorker).to receive(:enqueue)  # Mock SidekiqWorker.enqueue
      allow(Rails.logger).to receive(:info)      # Mock the logger for error handling
    end
  end

  describe '#perform' do
    context 'when the job is successful' do
      it 'enqueues the TransformUrlCannedResponses job' do
        # Perform the job
        described_class.new.perform(args)

        # Check if the correct job was enqueued
        expect(SidekiqWorker).to have_received(:enqueue).with(transform_url_canned_responses_class, args)
      end
    end
  end
end
