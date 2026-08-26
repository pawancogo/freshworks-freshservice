# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImportProcessor, type: :worker do
  include ::FactoryBot::Syntax::Methods
  let(:job) { create(:bulk_import_job, account: @account, status: 'queued') }
  let(:payload_data) { ::Array.new(100) { { subject: 'Test Ticket', description: 'Test Description' } } }
  let(:user_id) { Faker::Number.number(digits: 3) }
  let(:args) do
    {
      job_id: job.job_id,
      payload_json: payload_data.to_json,
      user_id: user_id
    }
  end

  subject(:worker) { described_class.new }

  describe '#perform' do
    before do
      allow(::BulkImport::JobEnqueuer).to receive(:push_bulk).and_return(::Array.new(10) { "jid-#{rand(1000)}" })
      allow(::Current::MigrationQueue).to receive(:enable_migration_queue!)
      allow(::Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
      allow(::Account).to receive(:current).and_return(@account)
    end

    it 'finds the job and marks it as processing' do
      worker.perform(args)
      expect(job.reload.status).to eq('processing')
    end

    it 'enqueues batches using JobEnqueuer.push_bulk' do
      # 100 records ÷ 10 batch_size = 10 batches
      expect(::BulkImport::JobEnqueuer).to receive(:push_bulk).with(
        ::BulkImportBatchProcessor,
        array_including(
          hash_including(job_id: job.job_id, entity_type: job.entity_type)
        )
      ).and_return(::Array.new(10) { "jid-#{rand(1000)}" })
      worker.perform(args)
    end

    it 'logs batch job count' do
      allow(::Rails.logger).to receive(:info).and_call_original
      expect(::Rails.logger).to receive(:info).with(/BulkImportProcessor enqueued 10 batch jobs/)
      worker.perform(args)
    end

    it 'passes correct arguments to batch processor' do
      expect(::BulkImport::JobEnqueuer).to receive(:push_bulk).with(
        ::BulkImportBatchProcessor,
        array_including(
          hash_including(
            job_id: job.job_id,
            entity_type: job.entity_type,
            total_records: job.total_records,
            user_id: user_id,
            batch_json: be_a(::String),
            start_index: be_a(::Integer)
          )
        )
      ).and_return(::Array.new(10) { "jid-#{rand(1000)}" })

      worker.perform(args)
    end

    it 'creates batches with correct start indices' do
      batch_indices = []
      allow(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, batch_jobs|
        batch_jobs.each { |batch_args| batch_indices << batch_args[:start_index] }
        ::Array.new(batch_jobs.size) { "jid-#{rand(1000)}" }
      end

      worker.perform(args)
      # 10 batches with batch_size 10: indices 0, 10, 20, 30, 40, 50, 60, 70, 80, 90
      expect(batch_indices).to eq([0, 10, 20, 30, 40, 50, 60, 70, 80, 90])
    end

    it 'creates batches with correct batch sizes' do
      batch_sizes = []
      allow(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, batch_jobs|
        batch_jobs.each do |batch_args|
          batch_data = ::JSON.parse(batch_args[:batch_json])
          batch_sizes << batch_data.size
        end
        ::Array.new(batch_jobs.size) { "jid-#{rand(1000)}" }
      end

      worker.perform(args)
      # 10 batches of 10 records each
      expect(batch_sizes).to eq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10])
    end

    context 'with smaller payload' do
      let(:payload_data) { ::Array.new(25) { { subject: 'Test Ticket' } } }

      it 'creates correct batches for smaller payload' do
        # 25 records ÷ 10 batch_size = 3 batches (10, 10, 5)
        expect(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, batch_jobs|
          expect(batch_jobs.size).to eq(3)
          ::Array.new(3) { "jid-#{rand(1000)}" }
        end
        worker.perform(args)
      end
    end

    context 'when job is not found' do
      let(:invalid_args) { args.merge(job_id: 'non-existent') }

      it 'raises ::NoMethodError due to nil job in error handler' do
        expect { worker.perform(invalid_args) }.to raise_error(::NoMethodError, /undefined method.*mark_as_failure!.*for nil/)
      end
    end

    context 'when JSON parsing fails' do
      let(:invalid_args) { args.merge(payload_json: 'invalid json') }

      it 'marks job as failed and re-raises error' do
        expect(::Rails.logger).to receive(:error).with(/BulkImportProcessor failed: job_id=#{job.job_id}/)
        expect { worker.perform(invalid_args) }.to raise_error(::JSON::ParserError)
        expect(job.reload.status).to eq('failure')
      end
    end

    context 'when processing fails with generic error' do
      before do
        allow(worker).to receive(:process_records).and_raise(::StandardError, 'Something went wrong')
      end

      it 'logs error, marks job as failed, and re-raises' do
        expect(::Rails.logger).to receive(:error).with(/BulkImportProcessor failed: job_id=#{job.job_id}/)

        expect { worker.perform(args) }.to raise_error(::StandardError, 'Something went wrong')
        expect(job.reload.status).to eq('failure')
      end

    end
  end

  describe 'private methods' do
    describe '#process_records' do
      let(:payload_data) { ::Array.new(35) { { subject: 'Test Ticket' } } }

      it 'processes records in correct batch sizes' do
        batch_count = 0
        allow(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_worker_class, batch_jobs|
          batch_count = batch_jobs.size
          index = 0
          while index < batch_jobs.size
            batch_args = batch_jobs[index]
            batch_data = ::JSON.parse(batch_args[:batch_json])
            case index
            when 0, 1, 2
              expect(batch_data.size).to eq(10)
              expect(batch_args[:start_index]).to eq(index * 10)
            when 3
              expect(batch_data.size).to eq(5) # Last batch with remainder
              expect(batch_args[:start_index]).to eq(30)
            end
            index += 1
          end
          ::Array.new(batch_jobs.size) { "jid-#{rand(1000)}" }
        end

        worker.send(:process_records, job, payload_data, user_id, 'create')
        expect(batch_count).to eq(4) # 35 records ÷ 10 = 4 batches (10, 10, 10, 5)
      end
    end
  end
end
