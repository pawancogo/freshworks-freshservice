# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImportBatchProcessor, type: :worker do
  include ::FactoryBot::Syntax::Methods
  let(:job) { create(:bulk_import_job, account: @account) }
  let(:batch_data) { ::Array.new(5) { { subject: "Test Ticket #{rand(100)}", description: 'Test Description' } } }
  let(:user_id) { Faker::Number.number(digits: 3) }
  let(:args) do
    {
      job_id: job.job_id,
      entity_type: job.entity_type,
      batch_json: batch_data.to_json,
      start_index: 0,
      total_records: job.total_records,
      user_id: user_id,
      bulk_action_name: 'create'
    }
  end

  subject(:worker) { described_class.new }

  describe '#perform' do
    before do
      allow(::BulkImport::JobEnqueuer).to receive(:push_bulk).and_return(::Array.new(5) { "jid-#{rand(1000)}" })
      allow(::Current::MigrationQueue).to receive(:enable_migration_queue!)
      allow(::Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
      allow(::Account).to receive(:current).and_return(@account)
    end

    it 'enqueues all records using JobEnqueuer.push_bulk' do
      expect(::BulkImport::JobEnqueuer).to receive(:push_bulk).with(
        ::BulkImportRecordProcessor,
        array_including(
          hash_including(job_id: job.job_id, entity_type: job.entity_type)
        )
      ).and_return(::Array.new(5) { "jid-#{rand(1000)}" })
      worker.perform(args)
    end

    it 'logs record job count' do
      allow(::Rails.logger).to receive(:info).and_call_original
      expect(::Rails.logger).to receive(:info).with(/BulkImportBatchProcessor enqueued 5 record jobs/)
      worker.perform(args)
    end

    it 'passes correct arguments to record processor' do
      record_args_collection = []
      allow(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, record_jobs|
        record_jobs.each { |record_args| record_args_collection << record_args }
        ::Array.new(record_jobs.size) { "jid-#{rand(1000)}" }
      end

      worker.perform(args)

      expect(record_args_collection).to all(
        include(
          job_id: job.job_id,
          entity_type: job.entity_type,
          total_records: job.total_records,
          user_id: user_id
        )
      )

      index = 0
      while index < record_args_collection.length
        record_args = record_args_collection[index]
        expect(record_args[:record_index]).to eq(index)
        expect(::JSON.parse(record_args[:record_json])).to eq(batch_data[index].stringify_keys)
        index += 1
      end
    end

    it 'calculates correct record indices with start_index offset' do
      args[:start_index] = 10
      record_indices = []

      allow(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, record_jobs|
        record_jobs.each { |record_args| record_indices << record_args[:record_index] }
        ::Array.new(record_jobs.size) { "jid-#{rand(1000)}" }
      end

      worker.perform(args)
      expect(record_indices).to eq([10, 11, 12, 13, 14])
    end

    context 'when JSON parsing fails' do
      let(:invalid_args) { args.merge(batch_json: 'invalid json') }

      it 'logs error and re-raises ::JSON::ParserError' do
        expect(::Rails.logger).to receive(:error).with(/BulkImportBatchProcessor failed: job_id=#{job.job_id}/)

        expect { worker.perform(invalid_args) }.to raise_error(::JSON::ParserError)
      end
    end

    context 'when processing fails with generic error' do
      before do
        allow(worker).to receive(:process_batch_records).and_raise(::StandardError, 'Something went wrong')
      end

      it 'logs error details and re-raises' do
        expect(::Rails.logger).to receive(:error).with(/BulkImportBatchProcessor failed: job_id=#{job.job_id} start_index=0/)

        expect { worker.perform(args) }.to raise_error(::StandardError, 'Something went wrong')
      end

    end

    context 'with empty batch' do
      let(:batch_data) { [] }

      it 'does not call record processor' do
        expect(::BulkImport::JobEnqueuer).to receive(:push_bulk).with(::BulkImportRecordProcessor, []).and_return([])
        worker.perform(args)
      end
    end

    context 'with single record batch' do
      let(:batch_data) { [{ subject: 'Single Test Ticket' }] }

      it 'processes single record' do
        expect(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, record_jobs|
          expect(record_jobs.size).to eq(1)
          ['jid-123']
        end
        worker.perform(args)
      end
    end
  end

  describe 'private methods' do
    describe '#process_batch_records' do
      it 'schedules record processor for each record with correct arguments' do
        record_processors = []
        allow(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, record_jobs|
          record_jobs.each { |record_args| record_processors << record_args }
          ::Array.new(record_jobs.size) { "jid-#{rand(1000)}" }
        end

        worker.send(
          :process_batch_records,
          job.job_id,
          job.entity_type,
          batch_data,
          5, # start_index
          @account.id,
          job.total_records,
          user_id, # user_id
          'create'
        )

        expect(record_processors.size).to eq(5)

        index = 0
        while index < record_processors.length
          record_args = record_processors[index]
          expect(record_args).to eq({
            job_id: job.job_id,
            entity_type: job.entity_type,
            record_json: batch_data[index].to_json,
            record_index: 5 + index, # start_index + batch_index
            total_records: job.total_records,
            user_id: user_id,
            account_id: @account.id,
            bulk_action_name: 'create'
          })
          index += 1
        end
      end
    end
  end
end
