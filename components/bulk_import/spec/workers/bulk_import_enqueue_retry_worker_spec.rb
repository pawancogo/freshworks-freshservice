# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImportEnqueueRetryWorker, type: :worker do
  subject(:worker) { described_class.new }

  let(:worker_class) { ::BulkImportProcessor }
  let(:worker_class_name) { 'BulkImportProcessor' }
  let(:retry_count) { 2 }

  before do
    allow(::Rails.logger).to receive(:error)
  end

  describe '#perform' do
    context 'when bulk is false (single job enqueue)' do
      let(:params) { { job_id: 'test-123', account_id: 1 } }
      let(:args) do
        {
          worker_class: worker_class_name,
          params: params,
          retry_count: retry_count,
          bulk: false
        }
      end

      before do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return('jid-123')
      end

      it 'calls JobEnqueuer.enqueue with correct worker class' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(
          worker_class,
          hash_including(job_id: 'test-123', account_id: 1)
        )
        worker.perform(args)
      end

      it 'merges retry count into params' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(
          worker_class,
          hash_including(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => retry_count)
        )
        worker.perform(args)
      end

      it 'preserves original params when merging retry count' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(
          worker_class,
          {
            job_id: 'test-123',
            account_id: 1,
            ::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => retry_count
          }
        )
        worker.perform(args)
      end

      context 'when worker class name is invalid' do
        let(:invalid_args) do
          {
            worker_class: 'NonExistentWorker',
            params: params,
            retry_count: retry_count,
            bulk: false
          }
        end

        it 'raises NameError when constantizing invalid class' do
          expect { worker.perform(invalid_args) }.to raise_error(::NameError)
        end
      end
    end

    context 'when bulk is true (bulk job enqueue)' do
      let(:jobs_params) do
        [
          { job_id: 'job-1', account_id: 1 },
          { job_id: 'job-2', account_id: 1 },
          { job_id: 'job-3', account_id: 1 }
        ]
      end
      let(:args) do
        {
          worker_class: worker_class_name,
          params: jobs_params,
          retry_count: retry_count,
          bulk: true
        }
      end

      before do
        allow(::BulkImport::JobEnqueuer).to receive(:push_bulk).and_return(%w[jid-1 jid-2 jid-3])
      end

      it 'calls JobEnqueuer.push_bulk with correct worker class' do
        expect(::BulkImport::JobEnqueuer).to receive(:push_bulk).with(
          worker_class,
          an_instance_of(::Array)
        )
        worker.perform(args)
      end

      it 'injects retry count only into first job params' do
        expect(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_wc, params_with_retry|
          expect(params_with_retry[0]).to include(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => retry_count)
          expect(params_with_retry[1]).not_to have_key(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY)
          expect(params_with_retry[2]).not_to have_key(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY)
          %w[jid-1 jid-2 jid-3]
        end
        worker.perform(args)
      end

      it 'preserves original params for all jobs' do
        expect(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_wc, params_with_retry|
          expect(params_with_retry[0]).to include(job_id: 'job-1', account_id: 1)
          expect(params_with_retry[1]).to eq(job_id: 'job-2', account_id: 1)
          expect(params_with_retry[2]).to eq(job_id: 'job-3', account_id: 1)
          %w[jid-1 jid-2 jid-3]
        end
        worker.perform(args)
      end

      context 'when worker class name is invalid' do
        let(:invalid_args) do
          {
            worker_class: 'NonExistentBulkWorker',
            params: jobs_params,
            retry_count: retry_count,
            bulk: true
          }
        end

        it 'raises NameError when constantizing invalid class' do
          expect { worker.perform(invalid_args) }.to raise_error(::NameError)
        end
      end

      context 'with single item in bulk params' do
        let(:single_job_params) { [{ job_id: 'job-1', account_id: 1 }] }
        let(:single_args) do
          {
            worker_class: worker_class_name,
            params: single_job_params,
            retry_count: retry_count,
            bulk: true
          }
        end

        before do
          allow(::BulkImport::JobEnqueuer).to receive(:push_bulk).and_return(%w[jid-1])
        end

        it 'handles single item bulk correctly' do
          expect(::BulkImport::JobEnqueuer).to receive(:push_bulk) do |_wc, params_with_retry|
            expect(params_with_retry.size).to eq(1)
            expect(params_with_retry[0]).to include(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => retry_count)
            %w[jid-1]
          end
          worker.perform(single_args)
        end
      end
    end

    context 'when enqueue fails with an error' do
      let(:params) { { job_id: 'test-123', account_id: 1 } }
      let(:args) do
        {
          worker_class: worker_class_name,
          params: params,
          retry_count: retry_count,
          bulk: false
        }
      end
      let(:error) { ::Redis::CannotConnectError.new('Connection refused') }

      before do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_raise(error)
      end

      it 'logs error with worker class name' do
        expect(::Rails.logger).to receive(:error).with(/worker=#{worker_class_name}/)
        expect { worker.perform(args) }.to raise_error(::Redis::CannotConnectError)
      end

      it 'logs error with retry count' do
        expect(::Rails.logger).to receive(:error).with(/retry_count=#{retry_count}/)
        expect { worker.perform(args) }.to raise_error(::Redis::CannotConnectError)
      end

      it 'logs error with bulk flag' do
        expect(::Rails.logger).to receive(:error).with(/bulk=false/)
        expect { worker.perform(args) }.to raise_error(::Redis::CannotConnectError)
      end

      it 'logs error with error class and message' do
        expect(::Rails.logger).to receive(:error).with(/error=Redis::CannotConnectError: Connection refused/)
        expect { worker.perform(args) }.to raise_error(::Redis::CannotConnectError)
      end

      it 'logs complete error message format' do
        expect(::Rails.logger).to receive(:error).with(
          'BulkImportEnqueueRetryWorker: Failed to retry enqueue - ' \
          "worker=#{worker_class_name} retry_count=#{retry_count} bulk=false " \
          'error=Redis::CannotConnectError: Connection refused'
        )
        expect { worker.perform(args) }.to raise_error(::Redis::CannotConnectError)
      end

      it 're-raises the original error' do
        expect { worker.perform(args) }.to raise_error(error)
      end
    end

    context 'when bulk enqueue fails with an error' do
      let(:jobs_params) do
        [
          { job_id: 'job-1', account_id: 1 },
          { job_id: 'job-2', account_id: 1 }
        ]
      end
      let(:args) do
        {
          worker_class: worker_class_name,
          params: jobs_params,
          retry_count: retry_count,
          bulk: true
        }
      end
      let(:error) { ::StandardError.new('Bulk enqueue failed') }

      before do
        allow(::BulkImport::JobEnqueuer).to receive(:push_bulk).and_raise(error)
      end

      it 'logs error with bulk=true' do
        expect(::Rails.logger).to receive(:error).with(/bulk=true/)
        expect { worker.perform(args) }.to raise_error(::StandardError)
      end

      it 'logs complete error message for bulk failure' do
        expect(::Rails.logger).to receive(:error).with(
          'BulkImportEnqueueRetryWorker: Failed to retry enqueue - ' \
          "worker=#{worker_class_name} retry_count=#{retry_count} bulk=true " \
          'error=StandardError: Bulk enqueue failed'
        )
        expect { worker.perform(args) }.to raise_error(::StandardError)
      end

      it 're-raises the original error' do
        expect { worker.perform(args) }.to raise_error(error)
      end
    end

    context 'with different retry counts' do
      let(:params) { { job_id: 'test-123', account_id: 1 } }

      before do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return('jid-123')
      end

      [0, 1, 5, 9].each do |count|
        it "handles retry_count=#{count}" do
          args = {
            worker_class: worker_class_name,
            params: params,
            retry_count: count,
            bulk: false
          }

          expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(
            worker_class,
            hash_including(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => count)
          )
          worker.perform(args)
        end
      end
    end

    context 'with different worker classes' do
      let(:params) { { job_id: 'test-123', account_id: 1 } }
      let(:args) do
        {
          worker_class: 'BulkImportBatchProcessor',
          params: params,
          retry_count: retry_count,
          bulk: false
        }
      end

      before do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return('jid-123')
      end

      it 'constantizes different worker class names' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(
          ::BulkImportBatchProcessor,
          hash_including(job_id: 'test-123')
        )
        worker.perform(args)
      end
    end
  end

  describe 'sidekiq_options' do
    it 'uses the fs_bulk_import queue' do
      expect(described_class.sidekiq_options['queue']).to eq(:fs_bulk_import)
    end

    it 'has retry disabled' do
      expect(described_class.sidekiq_options['retry']).to eq(0)
    end
  end
end
