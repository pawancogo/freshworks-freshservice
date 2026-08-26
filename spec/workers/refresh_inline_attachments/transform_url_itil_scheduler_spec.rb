# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RefreshInlineAttachments::TransformUrlItilScheduler, type: :worker do
  let(:args) { { old_domain: 'old.example.com', account_id: 1 } }
  let(:sidekiq_worker) { double('SidekiqWorker') }
  let(:description) { 'old.example.com  //img:old.example.com <img src=https://old.example.com/inline/attachment?token=eyJ0eXA>' }

  before do
    # Enable testing with Sidekiq, allowing jobs to be enqueued in memory.
    Sidekiq::Testing.fake! do
      schedule_attrs = FactoryBot.build(:itil_schedule, account_id: @account.id).attributes.compact
      schedule_attrs['created_at'] = Time.current
      schedule_attrs['updated_at'] = Time.current
      Itil::Schedule.upsert_all([schedule_attrs])
      test_schedule = Itil::Schedule.find_by(
        account_id: @account.id,
        name: schedule_attrs['name']
      )
      handler_attrs = FactoryBot.build(:itil_schedule_handler, account_id: @account.id, description_html: description, schedule_id: test_schedule.id).attributes.compact
      handler_attrs['created_at'] = Time.current
      handler_attrs['updated_at'] = Time.current
      Itil::ScheduleHandler.upsert_all([handler_attrs])
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Rails.logger).to receive(:info)
      allow(NewRelic::Agent).to receive(:notice_error)
    end
  end

  describe '#perform' do
    context 'when the job is successful' do
      it 'updates the catalog items content_html and enqueues the next job' do
        # Perform the job
        described_class.new.perform(args)

        # Ensure the next job was enqueued
        expect(SidekiqWorker).to have_received(:enqueue).with(RefreshInlineAttachments::TransformUrlPosts, args)
      end
    end

    context 'when an error occurs' do
      before do
        # Simulate an error during the job
        allow(Account.current.schedules).to receive(:includes).and_raise(StandardError, 'Something went wrong')
      end

      it 'logs the error and notifies NewRelic' do
        # Perform the job and expect it to raise an error
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')

        # Check if the error was logged correctly
        expect(Rails.logger).to have_received(:info).with(/Error in refreshing URL of inline attachment for RefreshInlineAttachments::TransformUrlItilScheduler/)

        # Check if NewRelic error notification was triggered
        expect(NewRelic::Agent).to have_received(:notice_error).with(kind_of(StandardError), hash_including(:account_id))
      end
    end

    context 'when processing schedule bodies with nil values' do

      let(:itil_schedule) { FactoryBot.build(:itil_schedule) }
      let(:itil_schedule_handler) { FactoryBot.build(:itil_schedule_handler, schedule: itil_schedule) }
      let(:schedule_relation) { double('ActiveRecord::Relation') }

      before do
        allow(Account.current.schedules).to receive(:includes).and_return(schedule_relation)
        allow(schedule_relation).to receive(:find_in_batches).and_yield([itil_schedule_handler])
      end

      context 'when scheduler body html is nil' do
        before do
          allow(itil_schedule_handler).to receive(:handler).and_return(nil)
          allow(itil_schedule_handler).to receive(:description_html)
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when scheduler_body body html is nil' do
        before do
          allow(itil_schedule_handler).to receive(:handler)
          allow(itil_schedule_handler).to receive(:description_html).and_return(nil)
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end
    end
  end

  describe '.sidekiq_retry_handler' do
    let(:msg) { { 'account_id' => 1, 'args' => [{ 'account_id' => 1, 'old_domain' => 'old.domain'}] } }
    let(:excep) { StandardError.new('Retry exhausted') }

    it 'handles retries and enqueues the job again' do
      # Mock the Sharding and Account interaction
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(1).and_return(double('Account', make_current: true))

      # Mock the SidekiqWorker.enqueue method
      expect(SidekiqWorker).to receive(:enqueue).with(RefreshInlineAttachments::TransformUrlPosts, msg['args'][0])

      # Call the retry handler
      described_class.sidekiq_retry_handler(msg, excep)
      described_class.sidekiq_retries_exhausted_block.call(msg, excep)
    end
  end
end
