# frozen_string_literal: true

require 'spec_helper'

RSpec.describe BulkImportJob, type: :model do
  include FactoryBot::Syntax::Methods

  describe 'associations' do
    it { should belong_to(:account) }
    it { should have_many(:bulk_import_job_records).dependent(:destroy) }
  end

  describe 'validations' do
    subject { build(:bulk_import_job, account: @account) }

    it { should validate_presence_of(:account_id) }
    it { should validate_presence_of(:entity_type) }
    it { should validate_presence_of(:total_records) }
    it { should validate_numericality_of(:total_records).is_greater_than(0) }
    it 'validates presence of job_id when not auto-generated' do
      job = BulkImportJob.new(account: @account, entity_type: 'ticket', total_records: 1)
      job.job_id = ''
      job.define_singleton_method(:generate_job_id) {} # Skip callback
      expect(job).not_to be_valid
      expect(job.errors[:job_id]).to include("can't be blank")
    end

    describe 'job_id uniqueness' do
      subject { create(:bulk_import_job, account: @account) }
      it { should validate_uniqueness_of(:job_id).scoped_to(:account_id).case_insensitive }
    end
  end

  describe 'enums' do
    it 'defines status enum' do
      expect(BulkImportJob.statuses).to eq({
        'queued' => 1,
        'processing' => 2,
        'success' => 3,
        'failure' => 4,
        'success_with_failure' => 5
      })
    end

    it 'defines entity_type enum' do
      expect(BulkImportJob.entity_types).to eq({
        'ticket' => 1,
        'note' => 2,
        'requester' => 3,
        'agent' => 4
      })
    end
  end

  describe 'callbacks' do
    describe 'before_validation' do
      it 'generates job_id on create' do
        job = BulkImportJob.new(account: @account, entity_type: 'ticket', total_records: 1)
        expect(job.job_id).to be_nil
        job.valid?
        expect(job.job_id).to be_present
        expect(job.job_id).to match(/\A[\w-]{36}\z/) # UUID format
      end

      it 'does not regenerate job_id on update' do
        job = create(:bulk_import_job, account: @account)
        original_job_id = job.job_id
        job.total_records = 5
        job.save!
        expect(job.job_id).to eq(original_job_id)
      end
    end
  end

  describe '#completed?' do
    it 'returns true for success status' do
      job = build(:bulk_import_job, account: @account, status: 'success')
      expect(job.completed?).to be true
    end

    it 'returns true for failure status' do
      job = build(:bulk_import_job, account: @account, status: 'failure')
      expect(job.completed?).to be true
    end

    it 'returns true for success_with_failure status' do
      job = build(:bulk_import_job, account: @account, status: 'success_with_failure')
      expect(job.completed?).to be true
    end

    it 'returns false for queued status' do
      job = build(:bulk_import_job, account: @account, status: 'queued')
      expect(job.completed?).to be false
    end

    it 'returns false for processing status' do
      job = build(:bulk_import_job, account: @account, status: 'processing')
      expect(job.completed?).to be false
    end
  end

  describe '#status_name' do
    it 'returns humanized status name' do
      job = build(:bulk_import_job, account: @account, status: 'success_with_failure')
      expect(job.status_name).to eq('Success with failure')
    end
  end

  describe '#mark_as_success!' do
    let(:job) { create(:bulk_import_job, account: @account, status: 'processing') }

    it 'updates status to success' do
      expect(job.completed_at).to be_nil
      job.mark_as_success!
      job.reload
      expect(job.status).to eq('success')
      expect(job.completed_at).to be_present
    end
  end

  describe '#mark_as_failure!' do
    let(:job) { create(:bulk_import_job, account: @account, status: 'processing') }

    it 'updates status to failure' do
      expect(job.completed_at).to be_nil
      job.mark_as_failure!
      job.reload
      expect(job.status).to eq('failure')
      expect(job.completed_at).to be_present
    end
  end

  describe '#mark_as_success_with_failure!' do
    let(:job) { create(:bulk_import_job, account: @account, status: 'processing') }

    it 'updates status to success_with_failure' do
      expect(job.completed_at).to be_nil
      job.mark_as_success_with_failure!
      job.reload
      expect(job.status).to eq('success_with_failure')
      expect(job.completed_at).to be_present
    end
  end

  describe '#mark_as_processing!' do
    let(:job) { create(:bulk_import_job, account: @account, status: 'queued') }

    it 'updates status to processing' do
      job.mark_as_processing!
      expect(job.reload.status).to eq('processing')
    end
  end

  describe 'Redis cache methods' do
    let(:job) { create(:bulk_import_job, account: @account, total_records: 5) }

    describe '#increment_bulk_job_success_count!' do
      it 'increments success count in Redis' do
        expect(BaseRedis).to receive(:incr_value_of_hash_key).with(
          "bulk_import_job:#{job.account_id}:#{job.job_id}:counters",
          'success_count',
          1
        )
        job.increment_bulk_job_success_count!
      end

      it 'increments by specified amount' do
        expect(BaseRedis).to receive(:incr_value_of_hash_key).with(
          "bulk_import_job:#{job.account_id}:#{job.job_id}:counters",
          'success_count',
          3
        )
        job.increment_bulk_job_success_count!(3)
      end
    end

    describe '#increment_bulk_job_failure_count!' do
      it 'increments failure count in Redis' do
        expect(BaseRedis).to receive(:incr_value_of_hash_key).with(
          "bulk_import_job:#{job.account_id}:#{job.job_id}:counters",
          'failure_count',
          1
        )
        job.increment_bulk_job_failure_count!
      end
    end

    describe '#bulk_job_success_count_from_cache' do
      it 'retrieves success count from Redis' do
        expect(BaseRedis).to receive(:get_value_from_hash_key).with(
          "bulk_import_job:#{job.account_id}:#{job.job_id}:counters",
          'success_count'
        ).and_return('5')

        expect(job.bulk_job_success_count_from_cache).to eq(5)
      end

      it 'returns 0 when Redis returns nil' do
        expect(BaseRedis).to receive(:get_value_from_hash_key).and_return(nil)
        expect(job.bulk_job_success_count_from_cache).to eq(0)
      end
    end

    describe '#bulk_job_failure_count_from_cache' do
      it 'retrieves failure count from Redis' do
        expect(BaseRedis).to receive(:get_value_from_hash_key).with(
          "bulk_import_job:#{job.account_id}:#{job.job_id}:counters",
          'failure_count'
        ).and_return('3')

        expect(job.bulk_job_failure_count_from_cache).to eq(3)
      end
    end

    describe '#reset_bulk_job_counters_cache!' do
      it 'deletes Redis counter key' do
        expect(BaseRedis).to receive(:remove_key).with(
          "bulk_import_job:#{job.account_id}:#{job.job_id}:counters"
        )
        job.reset_bulk_job_counters_cache!
      end
    end
  end

  describe '#update_counters!' do
    let(:job) { create(:bulk_import_job, account: @account, total_records: 5) }

    before do
      allow(job).to receive(:bulk_job_success_count_from_cache).and_return(2)
      allow(job).to receive(:bulk_job_failure_count_from_cache).and_return(1)
      allow(job).to receive(:reset_bulk_job_counters_cache!)
    end

    it 'updates counters from Redis cache' do
      job.update_counters!
      job.reload
      expect(job.processed_records).to eq(3)
      expect(job.successful_records).to eq(2)
      expect(job.failed_records).to eq(1)
    end

    it 'resets Redis counters cache after completion' do
      expect(job).to receive(:reset_bulk_job_counters_cache!)
      job.update_counters!
    end

    context 'when all records are processed successfully' do
      before do
        allow(job).to receive(:bulk_job_success_count_from_cache).and_return(5)
        allow(job).to receive(:bulk_job_failure_count_from_cache).and_return(0)
      end

      it 'marks job as success' do
        job.update_counters!
        expect(job.reload.status).to eq('success')
      end
    end

    context 'when all records failed' do
      before do
        allow(job).to receive(:bulk_job_success_count_from_cache).and_return(0)
        allow(job).to receive(:bulk_job_failure_count_from_cache).and_return(5)
      end

      it 'marks job as failure' do
        job.update_counters!
        expect(job.reload.status).to eq('failure')
      end
    end

    context 'when some records succeed and some fail' do
      before do
        allow(job).to receive(:bulk_job_success_count_from_cache).and_return(3)
        allow(job).to receive(:bulk_job_failure_count_from_cache).and_return(2)
      end

      it 'marks job as success_with_failure' do
        job.update_counters!
        expect(job.reload.status).to eq('success_with_failure')
      end
    end
  end

  describe 'table and primary key configuration' do
    it 'uses correct table name' do
      expect(BulkImportJob.table_name).to eq('bulk_import_jobs')
    end

    it 'uses correct primary key' do
      expect(BulkImportJob.primary_key).to eq('id')
    end
  end
end
