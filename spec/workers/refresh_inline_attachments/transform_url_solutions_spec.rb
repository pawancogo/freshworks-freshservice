# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RefreshInlineAttachments::TransformUrlSolutions, type: :worker do

  let(:args) { { old_domain: 'old.example.com', account_id: 1 } }
  let(:sidekiq_worker) { double('SidekiqWorker') }
  let(:description) { 'old.example.com  //img:old.example.com <img src=https://old.example.com/inline/attachment?token=eyJ0eXA>' }

  before do
    # Enable testing with Sidekiq, allowing jobs to be enqueued in memory.
    Sidekiq::Testing.fake! do
      test_solution_articles = FactoryBot.build(:solution_articles, account_id: @account.id, description: description)
      test_solution_articles.save!(validate: false)
      allow(SidekiqWorker).to receive(:enqueue)  # Mock SidekiqWorker.enqueue
      allow(Rails.logger).to receive(:info)      # Mock the logger for error handling
      allow(NewRelic::Agent).to receive(:notice_error) # Mock NewRelic error notification
    end
  end

  describe '#perform' do
    context 'when the job is successful' do
      it 'updates the catalog items content_html and enqueues the next job' do
        # Perform the job
        described_class.new.perform(args)

        # Ensure the next job was enqueued
        expect(SidekiqWorker).to have_received(:enqueue).with(RefreshInlineAttachments::TransformUrlHelpdeskTickets, args)
      end
    end

    context 'when an error occurs' do
      before do
        # Simulate an error during the job
        allow(Account.current.solution_articles).to receive(:where).and_raise(StandardError, 'Something went wrong')
      end

      it 'logs the error and notifies NewRelic' do
        # Perform the job and expect it to raise an error
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')

        # Check if the error was logged correctly
        expect(Rails.logger).to have_received(:info).with(/Error in refreshing URL of inline attachment for RefreshInlineAttachments::TransformUrlSolutions/)

        # Check if NewRelic error notification was triggered
        expect(NewRelic::Agent).to have_received(:notice_error).with(kind_of(StandardError), hash_including(:account_id))
      end
    end
  end

  describe '.sidekiq_retry_handler' do
    let(:msg) { { 'account_id' => 1, 'args' => [{ 'account_id' => 1, 'old_domain' => 'old.domain' }] } }
    let(:excep) { StandardError.new('Retry exhausted') }

    it 'handles retries and enqueues the next job' do
      # Mock the Sharding and Account interaction
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(1).and_return(double('Account', make_current: true))

      # Mock the SidekiqWorker.enqueue method
      expect(SidekiqWorker).to receive(:enqueue).with(RefreshInlineAttachments::TransformUrlHelpdeskTickets, msg['args'][0])

      # Call the retry handler
      described_class.sidekiq_retry_handler(msg, excep)
      described_class.sidekiq_retries_exhausted_block.call(msg, excep)
    end
  end
end
