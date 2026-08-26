# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RefreshInlineAttachments::TransformUrlChanges, type: :worker do
  let(:args) { { old_domain: 'old.example.com', account_id: 1 } }
  let(:sidekiq_worker) { double('SidekiqWorker') }
  let(:description) { 'old.example.com  //img:old.example.com <img src=https://old.example.com/inline/attachment?token=eyJ0eXA>' }

  before do
    # Enable testing with Sidekiq, allowing jobs to be enqueued in memory.
    Sidekiq::Testing.fake! do
      test_change = FactoryBot.build(:itil_change, status: 1, subject: 'test', account_id: @account.id)
      test_change.save!(validate: false)
      test_change_body = FactoryBot.build(:itil_change_bodies, change_id: test_change.id, account_id: @account.id, description: description, description_html: description)
      test_change_body.save!(validate: false)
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
        expect(SidekiqWorker).to have_received(:enqueue).with(RefreshInlineAttachments::TransformUrlItilNotes, args)
      end
    end

    context 'when an error occurs' do
      before do
        # Simulate an error during the job
        allow(Account.current.itil_changes).to receive(:includes).and_raise(StandardError, 'Something went wrong')
      end

      it 'logs the error and notifies NewRelic' do
        # Perform the job and expect it to raise an error
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')

        # Check if the error was logged correctly
        expect(Rails.logger).to have_received(:info).with(/Error in refreshing URL of inline attachment for RefreshInlineAttachments::TransformUrlChanges/)

        # Check if NewRelic error notification was triggered
        expect(NewRelic::Agent).to have_received(:notice_error).with(kind_of(StandardError), hash_including(:account_id))
      end
    end

    context 'when an description html is nil' do
      let(:change) { FactoryBot.build(:itil_change) }
      let(:change_body) { FactoryBot.build(:itil_change_bodies) }
      let(:changes_relation) { double('ActiveRecord::Relation') }

      before do
        # Simulate an error during the job
        allow(Account.current.itil_changes).to receive(:includes).and_return(changes_relation)
        allow(changes_relation).to receive(:find_in_batches).and_yield([change])
      end

      context 'when change_body is nil' do
        before do
          allow(change).to receive(:change_body).and_return(nil)
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when change_body.description_html is nil' do
        before do
          change_body = double('change_body')
          allow(change_body).to receive(:description_html).and_return(nil)
          allow(change).to receive(:change_body).and_return(change_body)
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end
    end
  end

  describe '.sidekiq_retry_handler' do
    let(:msg) { { 'account_id' => 1, 'args' => [{ 'account_id' => 1, 'old_domain' => 'old.domain' }] } }
    let(:excep) { StandardError.new('Retry exhausted') }

    it 'handles retries and enqueues the job again' do
      # Mock the Sharding and Account interaction
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(1).and_return(double('Account', make_current: true))

      # Mock the SidekiqWorker.enqueue method
      expect(SidekiqWorker).to receive(:enqueue).with(RefreshInlineAttachments::TransformUrlItilNotes, msg['args'][0])

      # Call the retry handler
      described_class.sidekiq_retry_handler(msg, excep)
      described_class.sidekiq_retries_exhausted_block.call(msg, excep)
    end
  end
end
