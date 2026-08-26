# frozen_string_literal: true

require 'spec_helper'

RSpec.describe BulkImportJobRecord, type: :model do
  include FactoryBot::Syntax::Methods
  let(:job) { create(:bulk_import_job, account: @account) }

  describe 'associations' do
    it { should belong_to(:account) }
    it { should belong_to(:bulk_import_job).optional }
  end

  describe 'validations' do
    subject { build(:bulk_import_job_record, account: @account, job_id: job.job_id) }

    it { should validate_presence_of(:account_id) }
    it { should validate_presence_of(:job_id) }
    it { should validate_presence_of(:record_index) }
    it { should validate_numericality_of(:record_index).is_greater_than_or_equal_to(0) }
    it { should validate_presence_of(:status) }
  end

  describe 'enums' do
    it 'defines status enum' do
      expect(BulkImportJobRecord.statuses).to eq({
        'success' => 1,
        'failure' => 2,
        'processing' => 3
      })
    end

    it 'defines created_entity_type enum' do
      expect(BulkImportJobRecord.created_entity_types).to eq({
        'ticket' => 1,
        'note' => 2,
        'requester' => 3,
        'agent' => 4
      })
    end
  end

  describe 'scopes' do
    let!(:record1) { create(:bulk_import_job_record, account: @account, job_id: job.job_id, record_index: 0) }
    let!(:record2) { create(:bulk_import_job_record, account_id: 999, job_id: 'other-job', record_index: 0) }
    let!(:success_record) { create(:bulk_import_job_record, account: @account, job_id: job.job_id, status: 'success', record_index: 1) }
    let!(:failure_record) { create(:bulk_import_job_record, account: @account, job_id: job.job_id, status: 'failure', record_index: 2) }

    describe '.by_account' do
      it 'returns records for specified account' do
        expect(BulkImportJobRecord.by_account(@account.id)).to include(record1, success_record, failure_record)
        expect(BulkImportJobRecord.by_account(@account.id)).not_to include(record2)
        expect(BulkImportJobRecord.unscoped.by_account(999)).to include(record2)
      end
    end

    describe '.by_job' do
      it 'returns records for specified job' do
        expect(BulkImportJobRecord.by_job(job.job_id)).to include(record1, success_record, failure_record)
        expect(BulkImportJobRecord.by_job(job.job_id)).not_to include(record2)
      end
    end

    describe '.by_status' do
      it 'returns records with specified status' do
        expect(BulkImportJobRecord.by_status('success')).to include(success_record)
        expect(BulkImportJobRecord.by_status('success')).not_to include(failure_record, record1)
      end
    end

    describe '.successful' do
      it 'returns only successful records' do
        expect(BulkImportJobRecord.successful).to include(success_record)
        expect(BulkImportJobRecord.successful).not_to include(failure_record, record1)
      end
    end

    describe '.failed' do
      it 'returns only failed records' do
        expect(BulkImportJobRecord.failed).to include(failure_record)
        expect(BulkImportJobRecord.failed).not_to include(success_record, record1)
      end
    end
  end

  describe '#mark_as_success!' do
    let(:record) { create(:bulk_import_job_record, account: @account, job_id: job.job_id, status: 'processing', record_index: 3) }

    it 'updates record with success details' do
      record.mark_as_success!(123, 'ticket')

      record.reload
      expect(record.status).to eq('success')
      expect(record.created_entity_id).to eq(123)
      expect(record.created_entity_type).to eq('ticket')
      expect(record.error_code).to be_nil
      expect(record.error_message).to be_nil
      expect(record.error_details).to be_nil
    end

    it 'increments bulk job success count in Redis cache' do
      expect(record.bulk_import_job).to receive(:increment_bulk_job_success_count!)
      record.mark_as_success!(123, 'ticket')
    end

    context 'when bulk_import_job is nil' do
      before { allow(record).to receive(:bulk_import_job).and_return(nil) }

      it 'raises NoMethodError for increment_bulk_job_success_count!' do
        expect { record.mark_as_success!(123, 'ticket') }.to raise_error(NoMethodError, /undefined method.*increment_bulk_job_success_count!.*for nil/)
      end
    end
  end

  describe '#mark_as_failure!' do
    let(:record) { create(:bulk_import_job_record, account: @account, job_id: job.job_id, status: 'processing', record_index: 4) }

    context 'without error details' do
      it 'updates record with failure details' do
        record.mark_as_failure!(1001, 'Subject is required')

        record.reload
        expect(record.status).to eq('failure')
        expect(record.error_code).to eq(1001)
        expect(record.error_message).to eq('Subject is required')
        expect(record.error_details).to be_nil
        expect(record.created_entity_id).to be_nil
        expect(record.created_entity_type).to be_nil
      end
    end

    context 'with error details' do
      let(:error_details) { { 'field' => 'subject', 'reason' => 'blank' } }

      it 'updates record with failure and error details' do
        record.mark_as_failure!(1001, 'Subject is required', error_details)

        record.reload
        expect(record.status).to eq('failure')
        expect(record.error_code).to eq(1001)
        expect(record.error_message).to eq('Subject is required')
        expect(record.error_details).to eq(error_details)
      end
    end

    it 'increments bulk job failure count in Redis cache' do
      expect(record.bulk_import_job).to receive(:increment_bulk_job_failure_count!)
      record.mark_as_failure!(1001, 'Subject is required')
    end

    context 'when bulk_import_job is nil' do
      before { allow(record).to receive(:bulk_import_job).and_return(nil) }

      it 'raises NoMethodError for increment_bulk_job_failure_count!' do
        expect { record.mark_as_failure!(1001, 'Subject is required') }.to raise_error(NoMethodError, /undefined method.*increment_bulk_job_failure_count!.*for nil/)
      end
    end
  end


  describe '#formatted_error' do
    context 'for failed record' do
      let(:record) { build(:bulk_import_job_record, account: @account, status: 'failure', error_code: 1001, error_message: 'Subject is required') }

      it 'returns formatted error hash' do
        expect(record.formatted_error).to eq({
          code: 1001,
          message: 'Subject is required'
        })
      end
    end

    context 'for successful record' do
      let(:record) { build(:bulk_import_job_record, account: @account, status: 'success') }

      it 'returns nil' do
        expect(record.formatted_error).to be_nil
      end
    end

    context 'for processing record' do
      let(:record) { build(:bulk_import_job_record, account: @account, status: 'processing') }

      it 'returns nil' do
        expect(record.formatted_error).to be_nil
      end
    end
  end

  describe 'table and primary key configuration' do
    it 'uses correct table name' do
      expect(BulkImportJobRecord.table_name).to eq('bulk_import_job_records')
    end

    it 'uses correct primary key' do
      expect(BulkImportJobRecord.primary_key).to eq('id')
    end
  end

  describe 'foreign key relationship' do
    let(:job_record) { create(:bulk_import_job_record, job_id: job.job_id, account: @account, record_index: 5) }

    it 'can be associated with bulk_import_job via job_id' do
      expect(job_record.bulk_import_job).to eq(job)
    end
  end
end
