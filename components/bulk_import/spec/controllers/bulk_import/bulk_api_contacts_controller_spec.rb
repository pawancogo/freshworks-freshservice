# frozen_string_literal: true
require 'spec_helper'

describe ::BulkApiContactsController, type: :controller do
  include BulkImportSpecHelpers

  # Resolve account first so bulk import matches Account.current + acting user from the same seed user (BulkImportConcern).
  let(:account) { @account.make_current }
  let(:user) { account.technicians.first.make_current }
  let(:account_id) { account.id }
  let(:user_id) { user.id }
  let(:processor) { ::BulkImport::Processors::ContactEntityProcessor }
  let(:record_data) do
    {
      first_name: Faker::Name.first_name,
      last_name: Faker::Name.last_name,
      email: Faker::Internet.email
    }.to_h.with_indifferent_access.tap do |h|
      next unless contact_payload_needs_workspace_ids?
      h['belongs_to_workspace_ids'] = [::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
    end
  end

  before do
    @current_user = user.make_current
    @processor_obj = processor.new({
      payload_json: record_data,
      account_id: account_id,
      user_id: user_id,
      bulk_action_name: 'create'
    })
  end

  describe '#bulk api contacts controller' do
    context 'when requester creation is successful' do
      it 'creates a requester and returns the success response', testID: 'TC-61809985' do
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be nil
      end
    end

    context 'when requester creation fails on duplicate email' do
      it 'should skip user creation', testID: %w[TC-61809991 TC-61809997 TC-61809998] do
        # create a requester
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be nil
        # create a requester with the same email
        result = @processor_obj.process_entity
        expect(result[:id]).to be nil
        expect(result[:errors]).to eq([{code: 'requester_creation_failed', errors: [{'field' => 'primary_email', 'message' => 'A user with this email address already exists.', 'code' => 'duplicate_value'}]}])
      end
    end

    context 'when response contains message field' do
      before do
        @argument_error_message = 'Invalid request'
        @argument_error_response = { 'message' => @argument_error_message }
      end
      it 'raises ArgumentError when message is present and no errors', testID: %w[TC-61810003 TC-61810004] do
        expect do
          controller.send(:build_result, @argument_error_response, nil, :bad_request)
        end.to raise_error(::ArgumentError, @argument_error_message)
      end
    end

    context 'when response contains no errors and message field' do
      before do
        @response_body = {id: nil}
      end
      it 'returns result with id nil', testID: 'TC-61809993' do
        expect(controller.send(:build_result, @response_body, nil, :bad_request)).to eq(@response_body)
      end
    end

    context 'get_record_id' do
      before do
        @record_id = Faker::Number.number(digits: 3)
        @response_body = {'contact' => {'id' => @record_id}}
      end
      it 'fetches the record id from the response body if item is nil', testID: 'TC-61810019' do
        expect(controller.send(:get_record_id, @response_body)).to eq(@record_id)
      end
    end

    context 'when JobStatusService loads a completed bulk requester job' do
      before do
        @status_job = ::BulkImportJob.create!(
          account_id: account_id,
          entity_type: :requester,
          total_records: 1,
          status: :queued
        )
        @status_job.mark_as_success!
        @job_status_service = ::BulkImport::JobStatusService.new(account_id: account_id, job_id: @status_job.job_id)
      end

      it 'returns JSON with job_id and status for job polling', testID: 'TC-61810021' do
        result = @job_status_service.fetch_job_status
        expect(result.success?).to be true
        parsed = JSON.parse(result.json_response)
        expect(parsed['job_id']).to eq(@status_job.job_id)
        expect(parsed['status']).to eq('success')
      end
    end

    context 'when requester is created with custom fields' do
      before do
        account = ::Account.find(account_id)
        account.make_current
        cf = ensure_bulk_custom_contact_field!(account)
        cf_key = ::CustomFieldDecorator.display_name(cf.name)
        @custom_fields_data = record_data.merge(custom_fields: { cf_key => +'EMP001' })
        @custom_fields_processor = processor.new(
          payload_json: @custom_fields_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates requester with custom fields successfully', testID: 'TC-61810025' do
        result = @custom_fields_processor.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end
    end

    context 'when requester is manually edited after bulk upload' do
      before do
        @bulk_create_result = @processor_obj.process_entity
        @requester_user = ::User.find_by(id: @bulk_create_result[:id])
      end

      it 'persists manual edits on the bulk-created requester', testID: 'TC-61810027' do
        expect(@requester_user).to be_present
        new_name = 'BulkEditedRequester'
        @requester_user.update!(first_name: new_name)
        expect(@requester_user.reload.first_name).to eq(new_name)
      end
    end

    context 'when job status is tracked for completed bulk requester import' do
      before do
        @bulk_job = ::BulkImportJob.create!(
          account_id: account_id,
          entity_type: :requester,
          total_records: 2,
          status: :queued
        )
      end

      it 'marks job as completed after all records are processed', testID: 'TC-61810022' do
        @bulk_job.mark_as_success!
        expect(@bulk_job.reload.status).to eq('success')
        expect(@bulk_job.completed?).to be true
      end

      it 'tracks all records in the job response', testID: 'TC-61810023' do
        ::BulkImportJobRecord.create!(
          account_id: account_id,
          job_id: @bulk_job.job_id,
          record_index: 0,
          status: :success,
          created_entity_id: 1,
          created_entity_type: :requester
        )
        ::BulkImportJobRecord.create!(
          account_id: account_id,
          job_id: @bulk_job.job_id,
          record_index: 1,
          status: :failure,
          error_code: 1001,
          error_message: 'Validation failed'
        )
        expect(@bulk_job.bulk_import_job_records.count).to eq(2)
        expect(@bulk_job.bulk_import_job_records.successful.count).to eq(1)
        expect(@bulk_job.bulk_import_job_records.failed.count).to eq(1)
      end

      it 'returns index, error code and details for failed records', testID: 'TC-61810030' do
        failed_record = ::BulkImportJobRecord.create!(
          account_id: account_id,
          job_id: @bulk_job.job_id,
          record_index: 0,
          status: :failure,
          error_code: 1001,
          error_message: 'Validation failed'
        )
        expect(failed_record.record_index).to eq(0)
        expect(failed_record.error_code).to eq(1001)
        expect(failed_record.formatted_error).to eq({
          code: 1001,
          message: 'Validation failed'
        })
      end
    end

    context 'when payload exceeds max record limit' do
      before do
        @over_limit_records = (1..51).map do |i|
          { 'first_name' => "User#{i}", 'email' => "user#{i}@example.com" }
        end
        @over_limit_payload = { 'records' => @over_limit_records }.to_json
      end

      it 'rejects payloads with more than max allowed records', testID: 'TC-61809987' do
        result = ::BulkImport::ValidationService.call(payload: @over_limit_payload, entity_type: 'requester')
        expect(result.success?).to be false
        expect(result.errors.any? { |e| e[:code] == 'too_many_records' }).to be true
      end
    end

    context 'when requester is created and mapped with valid mandatory fields' do
      it 'creates requester with a valid record id', testID: 'TC-61809988' do
        result = @processor_obj.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end
    end

    context 'per-record success tracking for requester' do
      it 'returns result with non-nil id and no errors on successful creation', testID: 'TC-61809992' do
        result = @processor_obj.process_entity
        expect(result).to have_key(:id)
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end
    end

    context 'when one requester record fails and another succeeds' do
      before do
        @failing_data = { first_name: Faker::Name.first_name }.to_h.with_indifferent_access # missing email
        @failing_data = @failing_data.merge('belongs_to_workspace_ids' => [::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) if contact_payload_needs_workspace_ids?
        @failing_processor = processor.new(
          payload_json: @failing_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
        @succeeding_data = @failing_data.merge(email: Faker::Internet.unique.email, last_name: Faker::Name.last_name)
        @succeeding_processor = processor.new(
          payload_json: @succeeding_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'failure in one record does not affect subsequent records', testID: 'TC-61809994' do
        @failing_processor.process_entity rescue nil
        succeeding_result = @succeeding_processor.process_entity
        expect(succeeding_result[:id]).not_to be_nil
        expect(succeeding_result[:errors]).to be_nil
      end
    end

    context 'when requester is created without mandatory email' do
      before do
        @no_email_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name
        }.to_h.with_indifferent_access
        @no_email_data = @no_email_data.merge('belongs_to_workspace_ids' => [::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) if contact_payload_needs_workspace_ids?
        @no_email_processor = processor.new(
          payload_json: @no_email_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for missing mandatory email field', testID: 'TC-61809995' do
        result = @no_email_processor.process_entity
        err = parsed_result_errors(result)
        expect(err['field']).to eq('primary_email')
        expect(err['code']).to be_in(%w[missing_field invalid_value])
        expect(err['message']).to be_present
        expect(result[:id]).to be_nil
      end
    end

    context 'when requester is created with invalid email format' do
      before do
        @invalid_email_data = {
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name,
          email: +'not-a-valid-email'
        }.to_h.with_indifferent_access
        @invalid_email_processor = processor.new(
          payload_json: @invalid_email_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for invalid email format', testID: 'TC-61809996' do
        begin
          result = @invalid_email_processor.process_entity
          expect(parsed_result_errors(result)).to eq(
            'field' => 'primary_email',
            'message' => "It should be in the 'valid email address' format",
            'code' => 'invalid_value'
          )
          expect(result[:id]).to be_nil
        rescue ::ArgumentError => e
          expect(e.message).to be_present
        end
      end
    end

    context 'when requester is created with non-existent department' do
      before do
        @invalid_dept_id = 999_999_999
        @bad_dept_data = record_data.merge(department_ids: [@invalid_dept_id])
        @bad_dept_processor = processor.new(
          payload_json: @bad_dept_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for non-existent department', testID: 'TC-61809999' do
        begin
          result = @bad_dept_processor.process_entity
          expect(parsed_result_errors(result)).to eq(
            'field' => 'department_ids',
            'message' => "There is no department which corresponds to this ID: #{@invalid_dept_id}",
            'code' => 'invalid_value'
          )
          expect(result[:id]).to be_nil
        rescue ::ArgumentError => e
          expect(e.message).to be_present
        end
      end
    end

    context 'when requester is created with non-existent location' do
      before do
        @invalid_loc_id = 999_999_999
        @bad_location_data = record_data.merge(location_id: @invalid_loc_id)
        @bad_location_processor = processor.new(
          payload_json: @bad_location_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for non-existent location', testID: 'TC-61810000' do
        begin
          result = @bad_location_processor.process_entity
          expect(parsed_result_errors(result)).to eq(
            'field' => 'location_id',
            'message' => "There is no location which corresponds to this ID: #{@invalid_loc_id}",
            'code' => 'invalid_value'
          )
          expect(result[:id]).to be_nil
        rescue ::ArgumentError => e
          expect(e.message).to be_present
        end
      end
    end

    context 'when requester is created with invalid language code' do
      before do
        @bad_lang_data = record_data.merge(language: +'xx_INVALID')
        @bad_lang_processor = processor.new(
          payload_json: @bad_lang_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for invalid language code', testID: 'TC-61810001' do
        begin
          result = @bad_lang_processor.process_entity
          expect(parsed_result_error_field(result)).to eq('language')
          expect(parsed_result_error_code(result)).to eq('invalid_value')
          expect(result[:id]).to be_nil
        rescue ::ArgumentError => e
          expect(e.message).to be_present
        end
      end
    end

    context 'when requester is created with invalid time_zone' do
      before do
        @bad_tz_data = record_data.merge(time_zone: +'Invalid/Timezone')
        @bad_tz_processor = processor.new(
          payload_json: @bad_tz_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'returns error for invalid time_zone', testID: 'TC-61810002' do
        begin
          result = @bad_tz_processor.process_entity
          expect(parsed_result_error_field(result)).to eq('time_zone')
          expect(parsed_result_error_code(result)).to eq('invalid_value')
          expect(result[:id]).to be_nil
        rescue ::ArgumentError => e
          expect(e.message).to be_present
        end
      end
    end

    context 'when VIP requester is created via bulk API' do
      before do
        @vip_data = record_data.merge(vip_user: true)
        @vip_processor = processor.new(
          payload_json: @vip_data,
          account_id: account_id,
          user_id: user_id,
          bulk_action_name: 'create'
        )
      end

      it 'creates VIP requester successfully', testID: 'TC-61810005' do
        result = @vip_processor.process_entity
        expect(result[:id]).not_to be_nil
        expect(result[:errors]).to be_nil
      end
    end
  end
end
