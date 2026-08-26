# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImportRecordProcessor, type: :worker do
  include ::FactoryBot::Syntax::Methods
  let(:job) { create(:bulk_import_job, account: @account, total_records: 10) }
  let(:record_data) { { subject: 'Test Ticket', description: 'Test Description' } }
  let(:bulk_action_name) { 'create' }
  let(:user_id) { Faker::Number.number(digits: 3) }
  let(:args) do
    {
      job_id: job.job_id,
      entity_type: job.entity_type,
      record_json: record_data.to_json,
      record_index: 0,
      total_records: job.total_records,
      user_id: user_id,
      bulk_action_name: bulk_action_name
    }
  end

  let(:mock_processor) { double('EntityProcessor') }
  let(:entity_id) { Faker::Number.number(digits: 3) }
  let(:created_entity) { { id: entity_id } }

  subject(:worker) { described_class.new }

  describe '#perform' do
    let!(:job_record) do
      create(:bulk_import_job_record,
             job_id: job.job_id,
             account: @account,
             record_index: 0,
             status: 'processing'
      )
    end

    before do
      allow(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor).and_return(mock_processor)
      allow(mock_processor).to receive(:process_entity).with(no_args).and_return(created_entity)
      allow(job).to receive(:reload).and_return(job)
      allow(job).to receive(:update_counters!)
      allow(::Account).to receive(:current).and_return(@account)
    end

    it 'finds existing job record and processes it successfully' do
      expect { worker.perform(args) }.not_to change(::BulkImportJobRecord, :count)

      job_record.reload
      expect(job_record.job_id).to eq(job.job_id)
      expect(job_record.account_id).to eq(@account.id)
      expect(job_record.record_index).to eq(0)
      expect(job_record.status).to eq('success') # After processing
    end

    it 'creates job record if it does not exist' do
      # Remove the existing job record
      job_record.destroy

      expect { worker.perform(args) }.to change(::BulkImportJobRecord, :count).by(1)

      new_job_record = ::BulkImportJobRecord.last
      expect(new_job_record.job_id).to eq(job.job_id)
      expect(new_job_record.account_id).to eq(@account.id)
      expect(new_job_record.record_index).to eq(0)
      expect(new_job_record.status).to eq('success') # After processing
    end

    it 'gets the appropriate entity processor with args' do
      processor_args = {
        job_id: job.job_id,
        payload_json: { 'subject' => 'Test Ticket', 'description' => 'Test Description' },
        account_id: @account.id,
        user_id: user_id,
        bulk_action_name: bulk_action_name
      }
      expect(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor).with(job.entity_type.to_sym, processor_args)
      worker.perform(args)
    end

    it 'processes the entity without parameters' do
      expect(mock_processor).to receive(:process_entity).with(no_args)
      worker.perform(args)
    end

    it 'marks job record as successful' do
      worker.perform(args)

      job_record = ::BulkImportJobRecord.last
      expect(job_record.status).to eq('success')
      expect(job_record.created_entity_id).to eq(entity_id)
      expect(job_record.created_entity_type).to eq(job.entity_type)
    end

    it 'enables migration queue during processing' do
      expect(::Current::MigrationQueue).to receive(:enable_migration_queue!)
      worker.perform(args)
    end

    it 're-enables email notifications after process_record', testID: 'TC-61810018' do
      expect(::EmailNotification).to receive(:enable!).with(@account)
      worker.perform(args)
    end

    context 'when should_update_counters returns true' do
      before do
        allow(worker).to receive(:should_update_counters?).and_return(true)
        allow(::BulkImportJob).to receive(:find_by!).and_return(job)
      end

      it 'updates job counters' do
        expect(::BulkImportJob).to receive(:find_by!).with(job_id: job.job_id, account_id: @account.id)
        expect(job).to receive(:update_counters!)

        worker.perform(args)
      end
    end

    context 'when should_update_counters returns false' do
      before do
        allow(worker).to receive(:should_update_counters?).and_return(false)
      end

      it 'does not update job counters' do
        expect(job).not_to receive(:update_counters!)
        worker.perform(args)
      end
    end

    context 'when entity processing returns errors in response' do
      let(:response_with_errors) do
        {
          id: 'entity_id',
          errors: [
            {
              'code' => 'ticket_creation_failed',
              'errors' => [
                {
                  'field' => 'custom_text',
                  'message' => 'Unexpected/invalid field in request',
                  'code' => 'invalid_field'
                }
              ]
            },
            {
              'code' => 'attachment_creation_failed',
              'errors' => [
                { 'identifier' => 'attachment_url_1', 'message' => 'Forbidden' },
                { 'identifier' => 'attachment_url_2', 'message' => 'Presigned URL expired' }
              ]
            },
            {
              'code' => 'note_creation_failed',
              'errors' => [
                { 'identifier' => '0', 'message' => 'Any error message' },
                { 'identifier' => '1', 'message' => 'Another error message' }
              ]
            }
          ]
        }
      end

      before do
        allow(mock_processor).to receive(:process_entity).with(no_args).and_return(response_with_errors)
      end

      it 'logs the error with parent error code' do
        expect(::Rails.logger).to receive(:warn).with(/BulkImportRecord processing failed: job_id=#{job.job_id} record_index=0.*error_code=2001/)
        worker.perform(args)
      end

      it 'marks job record as failed with parent entity error code' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.status).to eq('failure')
        expect(job_record.error_code).to eq(2001) # PARENT_ENTITY_ERROR_CODE (ticket_creation_failed present)
      end

      it 'includes no error message for response errors' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.error_message).to be_nil
      end

      it 'includes error details with response errors' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.error_details).to have_key('errors')
        expect(job_record.error_details['errors']).to eq(response_with_errors[:errors])
      end
    end

    context 'when entity processing has single error type' do
      let(:response_with_ticket_error) do
        {
          id: 'entity_id',
          errors: [
            {
              'code' => 'ticket_creation_failed',
              'errors' => ['Subject cannot be blank']
            }
          ]
        }
      end

      before do
        allow(mock_processor).to receive(:process_entity).with(no_args).and_return(response_with_ticket_error)
      end

      it 'marks job record as failed with ticket creation error code' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.status).to eq('failure')
        expect(job_record.error_code).to eq(2001)
        expect(job_record.error_message).to be_nil
      end
    end

    context 'when entity processing has unknown error type' do
      let(:response_with_unknown_error) do
        {
          id: 'entity_id',
          errors: [
            {
              'code' => 'Unknown_Error',
              'errors' => ['Something went wrong']
            }
          ]
        }
      end

      before do
        allow(mock_processor).to receive(:process_entity).with(no_args).and_return(response_with_unknown_error)
      end

      it 'marks job record as failed with generic response error code' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.status).to eq('failure')
        expect(job_record.error_code).to eq(2000) # Generic response error
      end
    end

    context 'when entity processing fails with exception' do
      let(:error) { ::ActiveRecord::RecordInvalid.new }

      before do
        allow(mock_processor).to receive(:process_entity).with(no_args).and_raise(error)
      end

      it 'logs the error' do
        expect(::Rails.logger).to receive(:warn).with(/BulkImportRecord processing failed: job_id=#{job.job_id} record_index=0/)
        worker.perform(args)
      end

      it 'marks job record as failed with correct error code' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.status).to eq('failure')
        expect(job_record.error_code).to eq(1000) # ActiveRecord::RecordInvalid
      end

      it 'includes error details with backtrace' do
        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.error_details).to have_key('backtrace')
        expect(job_record.error_details['backtrace']).to be_an(::Array)
      end

      it 'handles error with nil backtrace' do
        error_with_nil_backtrace = ::ActiveRecord::RecordInvalid.new
        allow(error_with_nil_backtrace).to receive(:backtrace).and_return(nil)
        allow(mock_processor).to receive(:process_entity).with(no_args).and_raise(error_with_nil_backtrace)

        worker.perform(args)

        job_record = ::BulkImportJobRecord.last
        expect(job_record.status).to eq('failure')
        expect(job_record.error_details).to have_key('backtrace')
        expect(job_record.error_details['backtrace']).to be_nil
      end
    end

    context 'when JSON parsing fails' do
      let(:invalid_args) { args.merge(record_json: 'invalid json') }

      it 'logs error and re-raises' do
        expect(::Rails.logger).to receive(:error).with(/BulkImportRecordProcessor failed: job_id=#{job.job_id}/)

        expect { worker.perform(invalid_args) }.to raise_error(::JSON::ParserError)
      end

      it 'does not call handle_processing_error when job_record is nil' do
        # Remove the job_record so it will be nil when found
        job_record.destroy
        expect(worker).not_to receive(:handle_processing_error)
        expect { worker.perform(invalid_args) }.to raise_error(::JSON::ParserError)
      end

      it 'calls handle_processing_error when job_record exists but error occurs after account setup' do
        # job_record exists, but an error occurs in process_record - should call handle_processing_error
        allow(worker).to receive(:process_record).and_raise(::StandardError.new('Process record failed'))
        expect(worker).to receive(:handle_processing_error).with(job_record, instance_of(::StandardError), job.job_id, 0, job.entity_type.to_s)
        expect { worker.perform(args) }.to raise_error(::StandardError, 'Process record failed')
      end
    end

    context 'when entity creation returns nil id' do
      let(:entity_data_with_nil_id) { { id: nil } }

      before do
        allow(mock_processor).to receive(:process_entity).with(no_args).and_return(entity_data_with_nil_id)
      end

      it 'logs the error for ticket creation failure' do
        expect(::Rails.logger).to receive(:warn).with(/BulkImportRecord processing failed: job_id=#{job.job_id} record_index=0 entity_type=#{job.entity_type} error_code=1001 error=invalid data/)

        worker.perform(args)
      end

      it 'marks job record as failed with ArgumentError code (1001)' do
        worker.perform(args)

        job_record.reload
        expect(job_record.status).to eq('failure')
        expect(job_record.error_code).to eq(1001)
        expect(job_record.error_message).to eq('invalid data')
      end

      it 'does not include backtrace in error_details' do
        worker.perform(args)

        job_record.reload
        expect(job_record.error_details).to be_nil
      end

      it 'does not raise error but handles it gracefully' do
        expect do
          worker.perform(args)
        end.not_to raise_error
      end
    end

    context 'when entity creation returns nil id with errors present' do
      let(:entity_data_with_nil_id_and_errors) do
        {
          id: nil,
          errors: [
            {
              'code' => 'ticket_creation_failed',
              'errors' => ['Subject cannot be blank']
            }
          ]
        }
      end

      before do
        allow(mock_processor).to receive(:process_entity).with(no_args).and_return(entity_data_with_nil_id_and_errors)
      end

      it 'does not raise ArgumentError and handles errors through normal error flow' do
        expect do
          worker.perform(args)
        end.not_to raise_error
      end

      it 'marks job record as failed with parent entity error code (2001)' do
        worker.perform(args)

        job_record.reload
        expect(job_record.status).to eq('failure')
        expect(job_record.error_code).to eq(2001) # PARENT_ENTITY_ERROR_CODE
        expect(job_record.error_message).to be_nil
      end

      it 'includes error details with response errors' do
        worker.perform(args)

        job_record.reload
        expect(job_record.error_details).to have_key('errors')
        expect(job_record.error_details['errors']).to eq(entity_data_with_nil_id_and_errors[:errors])
      end

      it 'logs the error with parent error code' do
        expect(::Rails.logger).to receive(:warn).with(/BulkImportRecord processing failed: job_id=#{job.job_id} record_index=0.*error_code=2001/)
        worker.perform(args)
      end
    end

  end

  describe '#extract_error_code' do

    it 'returns 1001 for ArgumentError' do
      error = ::ArgumentError.new
      expect(worker.send(:extract_error_code, error)).to eq(1001)
    end

    it 'returns 1000 for generic errors' do
      error = ::StandardError.new
      expect(worker.send(:extract_error_code, error)).to eq(1000)
    end
  end

  describe '#determine_error_code' do
    it 'returns 2001 for ticket_creation_failed' do
      errors = [{ 'code' => 'ticket_creation_failed' }]
      expect(worker.send(:determine_error_code, errors)).to eq(2001)
    end

    it 'returns 2002 for note_creation_failed' do
      errors = [{ 'code' => 'note_creation_failed' }]
      expect(worker.send(:determine_error_code, errors)).to eq(2002)
    end

    it 'returns 2002 for attachment_creation_failed' do
      errors = [{ 'code' => 'attachment_creation_failed' }]
      expect(worker.send(:determine_error_code, errors)).to eq(2002)
    end

    it 'returns 2001 when ticket_creation_failed is present with other errors' do
      errors = [
        { 'code' => 'ticket_creation_failed' },
        { 'code' => 'attachment_creation_failed' },
        { 'code' => 'note_creation_failed' }
      ]
      expect(worker.send(:determine_error_code, errors)).to eq(2001)
    end

    it 'returns 2002 for mixed child entity errors without ticket_creation_failed' do
      errors = [
        { 'code' => 'attachment_creation_failed' },
        { 'code' => 'note_creation_failed' }
      ]
      expect(worker.send(:determine_error_code, errors)).to eq(2002)
    end

    it 'handles symbol keys' do
      errors = [{ code: 'ticket_creation_failed' }]
      expect(worker.send(:determine_error_code, errors)).to eq(2001)
    end

    context 'with parent entity errors' do
      it 'returns 2001 for agent_creation_failed' do
        errors = [{ 'code' => 'agent_creation_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2001)
      end

      it 'returns 2001 for requester_creation_failed' do
        errors = [{ 'code' => 'requester_creation_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2001)
      end

      it 'returns 2001 for ticket_update_failed' do
        errors = [{ 'code' => 'ticket_update_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2001)
      end

      it 'returns 2001 for agent_update_failed' do
        errors = [{ 'code' => 'agent_update_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2001)
      end
    end

    context 'with child entity errors' do
      it 'returns 2002 for note_creation_failed (always child)' do
        errors = [{ 'code' => 'note_creation_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2002)
      end

      it 'returns 2002 for attachment_creation_failed (always child)' do
        errors = [{ 'code' => 'attachment_creation_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2002)
      end

      it 'returns 2002 for note_update_failed' do
        errors = [{ 'code' => 'note_update_failed' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2002)
      end
    end

    context 'with generic errors' do
      it 'returns 2000 for Unknown_Error' do
        errors = [{ 'code' => 'Unknown_Error' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2000)
      end

      it 'returns 2000 for error codes not matching the entity error pattern' do
        errors = [{ 'code' => 'Some_Random_Code' }]
        expect(worker.send(:determine_error_code, errors)).to eq(2000)
      end
    end
  end

  describe '#should_update_counters?' do
    before do
      allow(::BaseRedis).to receive(:get_value_from_hash_key).and_return('0')
    end

    context 'when Redis counters indicate job completion' do
      it 'returns true when processed count equals total records' do
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'success_count').and_return('8')
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'failure_count').and_return('2')

        expect(worker.send(:should_update_counters?, job.job_id, @account.id, 10)).to be true
      end

      it 'returns true when processed count exceeds total records' do
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'success_count').and_return('7')
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'failure_count').and_return('5')

        expect(worker.send(:should_update_counters?, job.job_id, @account.id, 10)).to be true
      end
    end

    context 'when Redis counters indicate job is incomplete' do
      it 'returns false when processed count is less than total records' do
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'success_count').and_return('3')
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'failure_count').and_return('2')

        expect(worker.send(:should_update_counters?, job.job_id, @account.id, 10)).to be false
      end

      it 'returns false when no records have been processed' do
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'success_count').and_return('0')
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'failure_count').and_return('0')

        expect(worker.send(:should_update_counters?, job.job_id, @account.id, 10)).to be false
      end
    end

    context 'when Redis returns nil values' do
      it 'treats nil as 0 and returns false for incomplete jobs' do
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'success_count').and_return(nil)
        allow(::BaseRedis).to receive(:get_value_from_hash_key).with("bulk_import_job:#{@account.id}:#{job.job_id}:counters", 'failure_count').and_return(nil)

        expect(worker.send(:should_update_counters?, job.job_id, @account.id, 10)).to be false
      end
    end

    it 'constructs correct Redis key' do
      expected_key = "bulk_import_job:#{@account.id}:#{job.job_id}:counters"

      expect(::BaseRedis).to receive(:get_value_from_hash_key).with(expected_key, 'success_count').and_return('5')
      expect(::BaseRedis).to receive(:get_value_from_hash_key).with(expected_key, 'failure_count').and_return('5')

      worker.send(:should_update_counters?, job.job_id, @account.id, 10)
    end
  end

  describe 'private methods' do

    describe '#process_entity' do
      before do
        allow(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor).and_return(mock_processor)
        allow(mock_processor).to receive(:process_entity).with(no_args).and_return(created_entity)
      end

      it 'gets processor with correct arguments' do
        expected_args = {
          job_id: job.job_id,
          payload_json: ::JSON.parse(record_data.stringify_keys.to_json),
          account_id: @account.id,
          user_id: user_id,
          bulk_action_name: bulk_action_name
        }
        expect(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor).with(job.entity_type.to_sym, expected_args)
        worker.send(:process_entity, job.job_id, job.entity_type, record_data.stringify_keys, @account.id, user_id, bulk_action_name)
      end

      it 'returns entity data from processor' do
        result = worker.send(:process_entity, job.job_id, job.entity_type, record_data.stringify_keys, @account.id, user_id, bulk_action_name)
        expect(result).to eq(created_entity)
      end
    end

    describe '#handle_entity_result' do
      let(:job_record) { create(:bulk_import_job_record, job_id: job.job_id, account: @account, status: 'processing') }

      before do
        allow(worker).to receive(:handle_entity_errors)
        allow(worker).to receive(:handle_entity_success)
      end

      context 'when entity data has errors' do
        let(:entity_data_with_errors) { { id: 'entity_id', errors: [{ 'code' => 'ticket_creation_failed' }] } }

        it 'handles entity errors' do
          expect(worker).to receive(:handle_entity_errors).with(job_record, entity_data_with_errors[:errors], job.job_id, 0, job.entity_type)
          worker.send(:handle_entity_result, job_record, entity_data_with_errors, job.job_id, 0, job.entity_type)
        end
      end

      context 'when entity data has no errors' do
        it 'handles entity success' do
          expect(worker).to receive(:handle_entity_success).with(job_record, created_entity, job.job_id, 0, job.entity_type)
          worker.send(:handle_entity_result, job_record, created_entity, job.job_id, 0, job.entity_type)
        end
      end
    end

    describe '#handle_entity_errors' do
      let(:job_record) { create(:bulk_import_job_record, job_id: job.job_id, account: @account, status: 'processing') }
      let(:errors) { [{ 'code' => 'ticket_creation_failed', 'errors' => ['Subject is required'] }] }

      before do
        allow(job_record).to receive(:mark_as_failure!)
      end

      it 'marks job record as failed with correct error code' do
        expect(job_record).to receive(:mark_as_failure!).with(2001, nil, { errors: errors })
        worker.send(:handle_entity_errors, job_record, errors, job.job_id, 0, job.entity_type)
      end
    end

    describe '#handle_entity_success' do
      let(:job_record) { create(:bulk_import_job_record, job_id: job.job_id, account: @account, status: 'processing') }

      before do
        allow(job_record).to receive(:mark_as_success!)
      end

      it 'marks job record as successful' do
        expect(job_record).to receive(:mark_as_success!).with(entity_id, job.entity_type)
        worker.send(:handle_entity_success, job_record, created_entity, job.job_id, 0, job.entity_type)
      end
    end

    describe '#handle_processing_error' do
      let(:job_record) { create(:bulk_import_job_record, job_id: job.job_id, account: @account, status: 'processing') }
      let(:error) { ::ActiveRecord::RecordNotFound.new('Record not found') }

      before do
        allow(job_record).to receive(:mark_as_failure!)
      end

      it 'marks job record as failed with exception details' do
        expect(job_record).to receive(:mark_as_failure!).with(
          1000,
          'Record not found',
          { backtrace: error.backtrace }
        )
        worker.send(:handle_processing_error, job_record, error, job.job_id, 0, job.entity_type)
      end

      it 'does not include backtrace for ArgumentError' do
        argument_error = ::ArgumentError.new('invalid data')
        expect(job_record).to receive(:mark_as_failure!).with(
          1001,
          'invalid data',
          nil
        )
        worker.send(:handle_processing_error, job_record, argument_error, job.job_id, 0, job.entity_type)
      end

      it 'handles nil job_record gracefully with safe navigation' do
        expect(::Rails.logger).to receive(:warn).with(/BulkImportRecord processing failed/)

        expect do
          worker.send(:handle_processing_error, nil, error, job.job_id, 0, job.entity_type)
        end.not_to raise_error
      end
    end

    describe '#find_or_create_job_record' do
      context 'when job record already exists' do
        let!(:existing_job_record) do
          create(:bulk_import_job_record,
                 job_id: job.job_id,
                 account: @account,
                 record_index: 0,
                 status: 'processing'
          )
        end

        it 'finds and returns existing job record' do
          result = worker.send(:find_or_create_job_record, job.job_id, @account.id, 0)
          expect(result).to eq(existing_job_record)
          expect(result.status).to eq('processing')
        end

        it 'does not create a new record' do
          expect do
            worker.send(:find_or_create_job_record, job.job_id, @account.id, 0)
          end.not_to change(::BulkImportJobRecord, :count)
        end
      end

      context 'when job record does not exist' do
        it 'creates and returns a new job record' do
          expect do
            result = worker.send(:find_or_create_job_record, job.job_id, @account.id, 0)
            expect(result).to be_a(::BulkImportJobRecord)
            expect(result.job_id).to eq(job.job_id)
            expect(result.account_id).to eq(@account.id)
            expect(result.record_index).to eq(0)
            expect(result.status).to eq('processing')
          end.to change(::BulkImportJobRecord, :count).by(1)
        end
      end

      context 'with different record indices' do
        it 'creates separate records for different indices' do
          expect do
            worker.send(:find_or_create_job_record, job.job_id, @account.id, 0)
            worker.send(:find_or_create_job_record, job.job_id, @account.id, 1)
          end.to change(::BulkImportJobRecord, :count).by(2)
        end

        it 'creates records with correct indices' do
          record1 = worker.send(:find_or_create_job_record, job.job_id, @account.id, 0)
          record2 = worker.send(:find_or_create_job_record, job.job_id, @account.id, 1)

          expect(record1.record_index).to eq(0)
          expect(record2.record_index).to eq(1)
        end
      end
    end

    describe '#normalize_tags!' do
      context 'when tags are present and unsorted' do
        let(:record_data_with_unsorted_tags) do
          { 'subject' => 'Test', 'tags' => %w[zebra apple monkey banana] }
        end

        it 'sorts tags alphabetically' do
          worker.send(:normalize_tags!, record_data_with_unsorted_tags)
          expect(record_data_with_unsorted_tags['tags']).to eq(%w[apple banana monkey zebra])
        end
      end

      context 'when tags contain mixed case' do
        let(:record_data_with_mixed_case_tags) do
          { 'subject' => 'Test', 'tags' => %w[Zebra apple Monkey banana] }
        end

        it 'sorts case-sensitively (uppercase before lowercase)' do
          worker.send(:normalize_tags!, record_data_with_mixed_case_tags)
          # ASCII ordering: uppercase comes before lowercase
          expect(record_data_with_mixed_case_tags['tags']).to eq(%w[Monkey Zebra apple banana])
        end
      end

      context 'when tags contain numbers and strings' do
        let(:record_data_with_numeric_tags) do
          { 'subject' => 'Test', 'tags' => %w[tag3 tag1 tag10 tag2] }
        end

        it 'sorts lexicographically' do
          worker.send(:normalize_tags!, record_data_with_numeric_tags)
          # Lexicographic sort: '10' comes before '2'
          expect(record_data_with_numeric_tags['tags']).to eq(%w[tag1 tag10 tag2 tag3])
        end
      end

      context 'when tags are already sorted' do
        let(:record_data_with_sorted_tags) do
          { 'subject' => 'Test', 'tags' => %w[apple banana cherry] }
        end

        it 'keeps them sorted' do
          worker.send(:normalize_tags!, record_data_with_sorted_tags)
          expect(record_data_with_sorted_tags['tags']).to eq(%w[apple banana cherry])
        end
      end

      context 'when tags array has single element' do
        let(:record_data_with_single_tag) do
          { 'subject' => 'Test', 'tags' => ['onlytag'] }
        end

        it 'returns the same single element' do
          worker.send(:normalize_tags!, record_data_with_single_tag)
          expect(record_data_with_single_tag['tags']).to eq(['onlytag'])
        end
      end

      context 'when tags array is empty' do
        let(:record_data_with_empty_tags) do
          { 'subject' => 'Test', 'tags' => [] }
        end

        it 'does not modify the empty array' do
          worker.send(:normalize_tags!, record_data_with_empty_tags)
          expect(record_data_with_empty_tags['tags']).to eq([])
        end
      end

      context 'when tags field is missing' do
        let(:record_data_without_tags) do
          { 'subject' => 'Test', 'description' => 'Test Desc' }
        end

        it 'does not add tags field' do
          worker.send(:normalize_tags!, record_data_without_tags)
          expect(record_data_without_tags).not_to have_key('tags')
        end
      end

      context 'when tags field is nil' do
        let(:record_data_with_nil_tags) do
          { 'subject' => 'Test', 'tags' => nil }
        end

        it 'does not raise error' do
          expect do
            worker.send(:normalize_tags!, record_data_with_nil_tags)
          end.not_to raise_error
        end

        it 'keeps tags as nil' do
          worker.send(:normalize_tags!, record_data_with_nil_tags)
          expect(record_data_with_nil_tags['tags']).to be_nil
        end
      end

      context 'when tags field is not an array' do
        let(:record_data_with_string_tags) do
          { 'subject' => 'Test', 'tags' => 'tag1,tag2,tag3' }
        end

        it 'does not modify non-array tags' do
          worker.send(:normalize_tags!, record_data_with_string_tags)
          expect(record_data_with_string_tags['tags']).to eq('tag1,tag2,tag3')
        end
      end

      context 'when tags contain special characters' do
        let(:record_data_with_special_char_tags) do
          { 'subject' => 'Test', 'tags' => ['tag#3', 'tag@1', 'tag$2', 'tag!4'] }
        end

        it 'sorts them based on ASCII values' do
          worker.send(:normalize_tags!, record_data_with_special_char_tags)
          # ASCII: ! < # < $ < @
          expect(record_data_with_special_char_tags['tags']).to eq(['tag!4', 'tag#3', 'tag$2', 'tag@1'])
        end
      end

      context 'when tags contain Unicode characters' do
        let(:record_data_with_unicode_tags) do
          { 'subject' => 'Test', 'tags' => %w[café apple Über zebra] }
        end

        it 'sorts them correctly' do
          worker.send(:normalize_tags!, record_data_with_unicode_tags)
          # 'Ü' (U+00DC) comes after lowercase letters in Unicode
          expect(record_data_with_unicode_tags['tags']).to eq(%w[apple café zebra Über])
        end
      end

      context 'when tags contain duplicate values' do
        let(:record_data_with_duplicate_tags) do
          { 'subject' => 'Test', 'tags' => %w[test testing test tagstest testing] }
        end

        it 'sorts without removing duplicates' do
          worker.send(:normalize_tags!, record_data_with_duplicate_tags)
          expect(record_data_with_duplicate_tags['tags']).to eq(%w[tagstest test test testing testing])
        end
      end

      context 'when tags contain symbols instead of strings' do
        let(:record_data_with_symbol_tags) do
          { 'subject' => 'Test', 'tags' => [:zebra, :apple, :monkey] }
        end

        it 'converts symbols to strings and sorts' do
          worker.send(:normalize_tags!, record_data_with_symbol_tags)
          expect(record_data_with_symbol_tags['tags']).to eq(%w[apple monkey zebra])
          expect(record_data_with_symbol_tags['tags'].first).to be_a(String)
        end
      end

      context 'when tags contain mixed types' do
        let(:record_data_with_mixed_type_tags) do
          { 'subject' => 'Test', 'tags' => ['zebra', :apple, 123, 'banana'] }
        end

        it 'converts all to strings and sorts' do
          worker.send(:normalize_tags!, record_data_with_mixed_type_tags)
          expect(record_data_with_mixed_type_tags['tags']).to eq(%w[123 apple banana zebra])
          expect(record_data_with_mixed_type_tags['tags'].all? { |t| t.is_a?(String) }).to be true
        end
      end

      context 'integration with process_record' do
        let(:job_record) { create(:bulk_import_job_record, job_id: job.job_id, account: @account, status: 'processing') }
        let(:record_data_with_tags) do
          { 'subject' => 'Test', 'tags' => %w[zebra apple monkey] }
        end

        before do
          allow(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor).and_return(mock_processor)
          allow(mock_processor).to receive(:process_entity).with(no_args).and_return(created_entity)
        end

        it 'normalizes tags before processing entity' do
          worker.send(:process_record, job_record, job.job_id, job.entity_type, record_data_with_tags, 0, @account.id, entity_id, bulk_action_name)

          # Verify tags were sorted
          expect(record_data_with_tags['tags']).to eq(%w[apple monkey zebra])
        end

        it 'passes sorted tags to entity processor' do
          expected_payload = {
            'subject' => 'Test',
            'tags' => %w[apple monkey zebra]
          }

          expect(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor) do |_entity_type, args|
            expect(args[:payload_json]).to eq(expected_payload)
            mock_processor
          end

          worker.send(:process_record, job_record, job.job_id, job.entity_type, record_data_with_tags, 0, @account.id, entity_id, bulk_action_name)
        end
      end
    end
  end
end
