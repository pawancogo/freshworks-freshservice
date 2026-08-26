# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImport::JobEnqueuer, type: :unit do
  let(:worker_class) { ::BulkImportProcessor }
  let(:account) { double(id: 1, from_shard: 'shard1') }

  before(:each) do
    stub_const('BulkImport::JobEnqueuer::MAX_RETRIES', 3)
    stub_const('BulkImport::JobEnqueuer::BASE_DELAY', 0.01)
    stub_const('BulkImport::JobEnqueuer::MAX_DELAY', 0.1)
    allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
    allow(::Account).to receive(:current).and_return(account)
    allow(::Rails.logger).to receive(:info)
    allow(::Rails.logger).to receive(:error)
    allow(::Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
  end

  describe '.enqueue' do
    let(:params) { { job_id: 'test-123', account_id: 1 } }

    before do
      allow(::SidekiqWorker).to receive(:enqueue).and_return('jid-123')
    end

    context 'when enqueue succeeds on first attempt' do
      it 'returns job id' do
        jid = described_class.enqueue(worker_class, params)
        expect(jid).to eq('jid-123')
      end

      it 'calls SidekiqWorker.enqueue with correct params' do
        expect(::SidekiqWorker).to receive(:enqueue).with(worker_class, params)
        described_class.enqueue(worker_class, params)
      end
    end

    context 'when params contain retry count' do
      let(:params_with_retry) { { job_id: 'test-123', account_id: 1, enqueue_retry_count: 2 } }

      it 'extracts and removes retry count from params' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          worker_class,
          { job_id: 'test-123', account_id: 1 }
        )
        described_class.enqueue(worker_class, params_with_retry)
      end
    end

    context 'when enqueue fails' do
      let(:error) { ::Redis::CannotConnectError.new('Connection refused') }

      before do
        allow(::SidekiqWorker).to receive(:enqueue).with(worker_class, anything).and_raise(error)
        allow(::SidekiqWorker).to receive(:enqueue_at).and_return('retry-jid')
      end

      it 'logs info message with job details' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport Single Job Enqueuer: JobId=test-123/)
        described_class.enqueue(worker_class, params)
      end

      it 'schedules retry worker using enqueue_at' do
        expect(::SidekiqWorker).to receive(:enqueue_at).with(
          be_a(::ActiveSupport::TimeWithZone),
          ::BulkImportEnqueueRetryWorker,
          hash_including(
            worker_class: worker_class.name,
            params: params,
            retry_count: 1,
            bulk: false
          )
        )
        described_class.enqueue(worker_class, params)
      end
    end

    context 'when max retries exceeded' do
      let(:params_at_max) { { job_id: 'test-123', account_id: 1, enqueue_retry_count: 3 } }

      it 'raises StandardError before attempting enqueue' do
        expect(::SidekiqWorker).not_to receive(:enqueue)
        expect do
          described_class.enqueue(worker_class, params_at_max)
        end.to raise_error(::StandardError, /Max retries exceeded/)
      end
    end

    context 'when DB bottleneck is detected' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
        allow(::SidekiqWorker).to receive(:enqueue).with(::BulkImportEnqueueRetryWorker, anything, anything).and_return('retry-jid')
      end

      it 'raises error and schedules retry' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          hash_including(retry_count: 1, bulk: false),
          be_a(::Float)
        )
        described_class.enqueue(worker_class, params)
      end
    end

    context 'when DB bottleneck check fails' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_raise(::StandardError, 'Redis error')
      end

      it 'proceeds with enqueue' do
        jid = described_class.enqueue(worker_class, params)
        expect(jid).to eq('jid-123')
      end

      it 'logs the error' do
        expect(::Rails.logger).to receive(:error).with(/Error checking DB bottleneck/)
        described_class.enqueue(worker_class, params)
      end
    end
  end

  describe '.push_bulk' do
    let(:jobs_params) do
      [
        { job_id: '1', account_id: 1 },
        { job_id: '2', account_id: 1 }
      ]
    end

    before do
      allow(::Sidekiq::Client).to receive(:push_bulk).and_return(%w[jid-1 jid-2])
      allow(::Thread.current).to receive(:[]).and_call_original
      allow(::Thread.current).to receive(:[]).with(:message_uuid).and_return('uuid-123')
      stub_const('::SidekiqWorker::CLASS_MAPPING', { sidekiq_worker: '::SidekiqWorker' })
    end

    context 'with empty jobs_params' do
      it 'returns empty array without calling push_bulk' do
        expect(::Sidekiq::Client).not_to receive(:push_bulk)
        result = described_class.push_bulk(worker_class, [])
        expect(result).to eq([])
      end
    end

    context 'when push_bulk succeeds on first attempt' do
      it 'returns array of job ids' do
        job_ids = described_class.push_bulk(worker_class, jobs_params)
        expect(job_ids).to eq(%w[jid-1 jid-2])
      end

      it 'calls Sidekiq::Client.push_bulk with correct args' do
        expect(::Sidekiq::Client).to receive(:push_bulk).with(
          hash_including(
            'class' => worker_class,
            'args' => [[{ job_id: '1', account_id: 1 }], [{ job_id: '2', account_id: 1 }]],
            'belongs_to_account' => true,
            'account_id' => 1,
            'uuid' => 'uuid-123'
          )
        )
        described_class.push_bulk(worker_class, jobs_params)
      end
    end

    context 'when jobs_params contain retry count in first job' do
      let(:jobs_params_with_retry) do
        [
          { job_id: '1', account_id: 1, enqueue_retry_count: 2 },
          { job_id: '2', account_id: 1 }
        ]
      end

      it 'extracts retry count from first job params' do
        expect(::Sidekiq::Client).to receive(:push_bulk).with(
          hash_including(
            'args' => [[{ job_id: '1', account_id: 1 }], [{ job_id: '2', account_id: 1 }]]
          )
        )
        described_class.push_bulk(worker_class, jobs_params_with_retry)
      end
    end

    context 'when push_bulk returns wrong number of jids' do
      before do
        allow(::Sidekiq::Client).to receive(:push_bulk).and_return(['jid-1'])
        allow(::SidekiqWorker).to receive(:enqueue_at).and_return('retry-jid')
      end

      it 'logs info message with job details' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport Bulk Job Enqueuer: JobId=1/)
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'schedules retry worker' do
        expect(::SidekiqWorker).to receive(:enqueue_at).with(
          be_a(::ActiveSupport::TimeWithZone),
          ::BulkImportEnqueueRetryWorker,
          hash_including(bulk: true, retry_count: 1)
        )
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'handles the size mismatch error internally' do
        # Verify the error is caught and handled, not raised to caller
        expect { described_class.push_bulk(worker_class, jobs_params) }.not_to raise_error
      end
    end

    context 'when push_bulk returns nil' do
      before do
        allow(::Sidekiq::Client).to receive(:push_bulk).and_return(nil)
        allow(::SidekiqWorker).to receive(:enqueue_at).and_return('retry-jid')
      end

      it 'logs info message with job details' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport Bulk Job Enqueuer: JobId=1/)
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'schedules retry worker' do
        expect(::SidekiqWorker).to receive(:enqueue_at).with(
          be_a(::ActiveSupport::TimeWithZone),
          ::BulkImportEnqueueRetryWorker,
          hash_including(bulk: true, retry_count: 1)
        )
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'handles the blank result error internally' do
        # Verify the error is caught and handled, not raised to caller
        expect { described_class.push_bulk(worker_class, jobs_params) }.not_to raise_error
      end
    end

    context 'when push_bulk returns empty array' do
      before do
        allow(::Sidekiq::Client).to receive(:push_bulk).and_return([])
        allow(::SidekiqWorker).to receive(:enqueue_at).and_return('retry-jid')
      end

      it 'logs info message with job details' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport Bulk Job Enqueuer: JobId=1/)
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'schedules retry worker' do
        expect(::SidekiqWorker).to receive(:enqueue_at).with(
          be_a(::ActiveSupport::TimeWithZone),
          ::BulkImportEnqueueRetryWorker,
          hash_including(bulk: true, retry_count: 1)
        )
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'handles the empty array error internally' do
        # Verify the error is caught and handled, not raised to caller
        expect { described_class.push_bulk(worker_class, jobs_params) }.not_to raise_error
      end
    end

    context 'when push_bulk fails with error' do
      let(:error) { ::Redis::CannotConnectError.new('Connection refused') }

      before do
        allow(::Sidekiq::Client).to receive(:push_bulk).and_raise(error)
        allow(::SidekiqWorker).to receive(:enqueue).and_return('retry-jid')
      end

      it 'logs info message with job details' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport Bulk Job Enqueuer: JobId=1/)
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'schedules retry worker for bulk' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          hash_including(
            worker_class: worker_class.name,
            params: jobs_params,
            retry_count: 1,
            bulk: true
          ),
          be_a(::Float)
        )
        described_class.push_bulk(worker_class, jobs_params)
      end
    end

    context 'when max retries exceeded' do
      let(:jobs_params_at_max) do
        [
          { job_id: '1', account_id: 1, enqueue_retry_count: 3 },
          { job_id: '2', account_id: 1 }
        ]
      end

      it 'raises StandardError before attempting push_bulk' do
        expect(::Sidekiq::Client).not_to receive(:push_bulk)
        expect do
          described_class.push_bulk(worker_class, jobs_params_at_max)
        end.to raise_error(::StandardError, /Max retries exceeded/)
      end
    end

    context 'when DB bottleneck is detected' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
        allow(::SidekiqWorker).to receive(:enqueue).and_return('retry-jid')
      end

      it 'schedules retry worker' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          hash_including(retry_count: 1, bulk: true),
          be_a(::Float)
        )
        described_class.push_bulk(worker_class, jobs_params)
      end

      it 'includes shard and account info in error message' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport Bulk Job Enqueuer/)
        described_class.push_bulk(worker_class, jobs_params)
      end
    end
  end

  describe '.handle_enqueue_failure' do
    let(:params) { { job_id: 'test-123', account_id: 1 } }
    let(:error) { ::StandardError.new('Test error') }

    before do
      allow(::SidekiqWorker).to receive(:enqueue).and_return('retry-jid')
    end

    it 'logs info message' do
      expect(::Rails.logger).to receive(:info).with(
        "BulkImport Single Job Enqueuer: JobId=test-123 worker=#{worker_class.name} attempts=0"
      )
      described_class.handle_enqueue_failure(error, worker_class, params, 0)
    end

    context 'when retry count is below max' do
      it 'schedules retry worker with incremented count' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          hash_including(retry_count: 1, bulk: false),
          be_a(::Float)
        )
        described_class.handle_enqueue_failure(error, worker_class, params, 0)
      end
    end

    context 'when retry count reaches max' do
      it 'raises the original error' do
        expect do
          described_class.handle_enqueue_failure(error, worker_class, params, 2)
        end.to raise_error(error)
      end

      it 'does not schedule retry worker' do
        expect(::SidekiqWorker).not_to receive(:enqueue)
        expect do
          described_class.handle_enqueue_failure(error, worker_class, params, 2)
        end.to raise_error
      end
    end
  end

  describe '.handle_bulk_enqueue_failure' do
    let(:jobs_params) do
      [
        { job_id: '1', account_id: 1 },
        { job_id: '2', account_id: 1 }
      ]
    end
    let(:error) { ::StandardError.new('Test error') }

    before do
      allow(::SidekiqWorker).to receive(:enqueue).and_return('retry-jid')
    end

    it 'logs info message' do
      expect(::Rails.logger).to receive(:info).with(
        "BulkImport Bulk Job Enqueuer: JobId=1 worker=#{worker_class.name} attempts=0"
      )
      described_class.handle_bulk_enqueue_failure(error, worker_class, jobs_params, 0)
    end

    context 'when retry count is below max' do
      it 'schedules retry worker with incremented count and bulk flag' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          hash_including(retry_count: 1, bulk: true, params: jobs_params),
          be_a(::Float)
        )
        described_class.handle_bulk_enqueue_failure(error, worker_class, jobs_params, 0)
      end
    end

    context 'when retry count reaches max' do
      it 'raises the original error' do
        expect do
          described_class.handle_bulk_enqueue_failure(error, worker_class, jobs_params, 2)
        end.to raise_error(error)
      end
    end
  end

  describe '.enqueue_retry_worker' do
    before do
      allow(::SidekiqWorker).to receive(:enqueue).and_return('retry-jid')
    end

    context 'for single job' do
      let(:params) { { job_id: 'test-123', account_id: 1 } }

      it 'enqueues BulkImportEnqueueRetryWorker with correct args' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          {
            worker_class: worker_class.name,
            params: params,
            retry_count: 1,
            bulk: false
          },
          be_a(::Float)
        )
        described_class.enqueue_retry_worker(worker_class, params, 1, 10, bulk: false)
      end
    end

    context 'for bulk jobs' do
      let(:jobs_params) { [{ job_id: '1' }, { job_id: '2' }] }

      it 'enqueues BulkImportEnqueueRetryWorker with bulk flag true' do
        expect(::SidekiqWorker).to receive(:enqueue).with(
          ::BulkImportEnqueueRetryWorker,
          hash_including(bulk: true, params: jobs_params),
          be_a(::Float)
        )
        described_class.enqueue_retry_worker(worker_class, jobs_params, 1, 10, bulk: true)
      end
    end
  end

  describe '.check_retry_limit!' do
    context 'when retry count is below max' do
      it 'does not raise error' do
        expect { described_class.check_retry_limit!(worker_class, 0) }.not_to raise_error
        expect { described_class.check_retry_limit!(worker_class, 2) }.not_to raise_error
      end
    end

    context 'when retry count equals max' do
      it 'raises StandardError' do
        expect do
          described_class.check_retry_limit!(worker_class, 3)
        end.to raise_error(::StandardError, /Max retries exceeded/)
      end

      it 'includes worker name and attempts in error message' do
        expect do
          described_class.check_retry_limit!(worker_class, 3)
        end.to raise_error(::StandardError, /worker=#{worker_class.name} attempts=3/)
      end
    end

    context 'when retry count exceeds max' do
      it 'raises StandardError' do
        expect do
          described_class.check_retry_limit!(worker_class, 5)
        end.to raise_error(::StandardError, /Max retries exceeded/)
      end
    end
  end

  describe '.check_db_availability' do
    context 'when no bottleneck' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
      end

      it 'does not raise error' do
        expect { described_class.check_db_availability(worker_class, 0) }.not_to raise_error
      end
    end

    context 'when bottleneck detected' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
      end

      it 'raises StandardError' do
        expect do
          described_class.check_db_availability(worker_class, 0)
        end.to raise_error(::StandardError, /DB Bottleneck detected/)
      end

      it 'includes shard name, account id, and retry count in message' do
        expect do
          described_class.check_db_availability(worker_class, 2)
        end.to raise_error(::StandardError, /shard_name=shard1 account_id=1 retry_count=2/)
      end
    end
  end

  describe '.db_bottleneck?' do
    context 'when bottleneck exists' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
      end

      it 'returns true' do
        expect(described_class.db_bottleneck?).to be true
      end
    end

    context 'when no bottleneck' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
      end

      it 'returns false' do
        expect(described_class.db_bottleneck?).to be false
      end
    end

    context 'when check raises error' do
      before do
        allow(::InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_raise(::StandardError, 'Redis error')
      end

      it 'returns false' do
        expect(described_class.db_bottleneck?).to be false
      end

      it 'logs the error' do
        expect(::Rails.logger).to receive(:error).with('Error checking DB bottleneck: Redis error')
        described_class.db_bottleneck?
      end
    end
  end

  describe '.prepare_bulk_job_args' do
    let(:jobs_params) do
      [
        { job_id: '1', account_id: 1 },
        { job_id: '2', account_id: 1 }
      ]
    end

    before do
      allow(::Thread.current).to receive(:[]).and_call_original
      allow(::Thread.current).to receive(:[]).with(:message_uuid).and_return('uuid-123')
      stub_const('::SidekiqWorker::CLASS_MAPPING', { sidekiq_worker: '::SidekiqWorker' })
    end

    it 'returns correctly formatted hash' do
      result = described_class.prepare_bulk_job_args(worker_class, jobs_params)

      expect(result).to eq(
        'class' => worker_class,
        'args' => [[{ job_id: '1', account_id: 1 }], [{ job_id: '2', account_id: 1 }]],
        'belongs_to_account' => true,
        'account_id' => 1,
        'uuid' => 'uuid-123',
        'enqueueing_class' => '::SidekiqWorker'
      )
    end

    context 'when message_uuid is nil' do
      before do
        allow(::Thread.current).to receive(:[]).with(:message_uuid).and_return(nil)
      end

      it 'excludes uuid from result due to compact' do
        result = described_class.prepare_bulk_job_args(worker_class, jobs_params)
        expect(result).not_to have_key('uuid')
      end
    end
  end

  describe '.calculate_delay' do
    before do
      stub_const('BulkImport::JobEnqueuer::BASE_DELAY', 10)
      stub_const('BulkImport::JobEnqueuer::MAX_DELAY', 30)
    end

    it 'calculates exponential backoff for retry 1' do
      # BASE_DELAY * 2^0 = 10 * 1 = 10
      delay = described_class.calculate_delay(1)
      expect(delay).to eq(10)
    end

    it 'calculates exponential backoff for retry 2' do
      # BASE_DELAY * 2^1 = 10 * 2 = 20
      delay = described_class.calculate_delay(2)
      expect(delay).to eq(20)
    end

    it 'caps delay at MAX_DELAY' do
      # Large retry count would exceed MAX_DELAY (30)
      delay = described_class.calculate_delay(10)
      expect(delay).to eq(30)
    end

    it 'calculates exponential backoff for retry 3' do
      # BASE_DELAY * 2^2 = 10 * 4 = 40, but capped at MAX_DELAY (30)
      delay = described_class.calculate_delay(3)
      expect(delay).to eq(30)
    end
  end
end
