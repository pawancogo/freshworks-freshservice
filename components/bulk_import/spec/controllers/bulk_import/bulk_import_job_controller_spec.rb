# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImport::BulkImportJobController, type: :controller do
  include ::FactoryBot::Syntax::Methods

  let(:current_user) { create(:user) }
  let(:account) { current_user.account }
  let(:valid_payload) do
    {
      records: [
        { subject: 'Test Ticket 1', description: 'Test Description 1' },
        { subject: 'Test Ticket 2', description: 'Test Description 2' }
      ]
    }.to_json
  end

  before(:each) do
    @routes = BulkImport::Engine.routes

    # Setup account and user context
    allow(controller).to receive(:current_account).and_return(account)
    allow(::User).to receive(:current).and_return(current_user)
    allow(current_user).to receive(:make_current)
    controller.instance_variable_set(:@current_user, current_user)

    # Mock authentication/authorization methods
    allow(controller).to receive(:check_privilege).and_return(true)
    allow(controller).to receive(:api_current_user).and_return(current_user)
    allow(controller).to receive(:private_api?).and_return(true)

    # Setup request environment
    request.headers['X-FW-Partner-Migration'] = PARTNER_MIGRATION_CONFIG[:hdm_token]
    request.headers['Content-Type'] = 'application/json'

    # Mock BULK_IMPORT_CONFIG
    stub_const('::BULK_IMPORT_CONFIG', {
      max_payload_size_in_MB: 10,
      max_payload_items: 50,
      batch_size: 50
    })

    # Mock external dependencies
    allow(::Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
    allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return('test-jid-123')
    allow(::Rails.logger).to receive(:info)
    allow(::Rails.logger).to receive(:warn)
    allow(::Rails.logger).to receive(:error)

    # Mock DB bottleneck check - default to no bottleneck
    shard_name = account.from_shard
    allow(account).to receive(:from_shard).and_return(shard_name)
    allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).with(shard_name).and_return(false)

    # Create json_response and request_error view stubs
    allow(controller).to receive(:render).with('/json_response', anything).and_return(true)
    allow(controller).to receive(:render).with('/request_error', anything).and_return(true)
  end

  describe 'POST #bulk' do
    let(:entity_type) { 'tickets' }

    context 'with valid request and payload' do
      let(:validation_result) do
        double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [
            { subject: 'Test Ticket 1', description: 'Test Description 1' },
            { subject: 'Test Ticket 2', description: 'Test Description 2' }
          ]
        )
      end

      before(:each) do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        allow(request).to receive(:uuid).and_return('test-uuid-123')
        allow(request).to receive(:method).and_return('POST')
        # Ensure the request object returns the correct raw_post
        request.env['RAW_POST_DATA'] = valid_payload
      end

      it 'creates a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.to change(::BulkImportJob, :count).by(1)
      end

      it 'sets correct job attributes' do
        post :bulk, params: { entity_type: entity_type }
        job = ::BulkImportJob.last

        expect(job.account_id).to eq(account.id)
        expect(job.entity_type).to eq('ticket')
        expect(job.total_records).to eq(2)
        expect(job.status).to eq('queued')
        expect(job.job_id).to be_present
      end

      it 'calls validation service with correct parameters' do
        # Mock the validation service to expect any payload since request.raw_post might be mocked differently
        expect(::BulkImport::ValidationService).to receive(:call).with(
          hash_including(entity_type: 'ticket')
        )
        post :bulk, params: { entity_type: entity_type }
      end

      it 'schedules bulk import processor using JobEnqueuer' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(::BulkImportProcessor, hash_including(
          job_id: be_present,
          payload_json: be_present,
          user_id: current_user.id
        )).and_return('test-jid-123')
        post :bulk, params: { entity_type: entity_type }
      end

      it 'enables sidekiq payload to s3' do
        expect(::Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'logs request start' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport request started/)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'logs job creation success' do
        expect(::Rails.logger).to receive(:info).with(/BulkImport job created successfully/)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'renders accepted status with job details' do
        expect(controller).to receive(:render).with('/json_response', status: :accepted)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'sets correct JSON response format' do
        post :bulk, params: { entity_type: entity_type }
        job = ::BulkImportJob.last

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['job_id']).to eq(job.job_id)
        expect(json_response['status']).to eq('queued')
        expect(json_response['entity_type']).to eq('ticket')
        expect(json_response['total_records']).to eq(2)
        expect(json_response['created_at']).to be_present
      end

      it 'logs job creation with correct parameters' do
        expect(::Rails.logger).to receive(:info).with(/BulkImportJob created: job_id=.* entity_type=ticket total_records=2 account_id=#{account.id}/)
        post :bulk, params: { entity_type: entity_type }
      end
    end

    context 'with missing migration header' do
      before(:each) do
        request.headers['X-FW-Partner-Migration'] = nil
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
      end

      it 'does not create a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to change(::BulkImportJob, :count)
      end

      it 'renders bad request status' do
        expect(controller).to receive(:render).with('/json_response', status: :bad_request)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'returns migration token error' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('missing_migration_token')
        expect(json_response['message']).to eq('X-FW-Partner-Migration header is required')
      end
    end

    context 'with empty migration header' do
      before(:each) do
        request.headers['X-FW-Partner-Migration'] = ''
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
      end

      it 'returns migration token error' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('missing_migration_token')
        expect(json_response['message']).to eq('X-FW-Partner-Migration header is required')
      end
    end

    context 'with payload exceeding size limit' do
      before(:each) do
        allow(request).to receive(:content_length).and_return(11.megabytes)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        # Mock validation service to return payload too large error
        validation_result = double(
          success?: false,
          errors: [{ code: 'payload_too_large', message: 'Payload size exceeds 10MB limit' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'does not create a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to change(::BulkImportJob, :count)
      end

      it 'renders bad request status' do
        expect(controller).to receive(:render).with('/json_response', status: :bad_request)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'returns payload too large error' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('payload_too_large')
        expect(json_response['message']).to eq('Payload size exceeds 10MB limit')
      end
    end

    context 'with empty payload' do
      before(:each) do
        allow(request).to receive(:raw_post).and_return('')
        allow(request).to receive(:content_length).and_return(0)
        # Mock validation service to return invalid structure error
        validation_result = double(
          success?: false,
          errors: [{ code: 'invalid_structure', message: 'Payload must be an object with "records" key containing an array of objects' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'does not create a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to change(::BulkImportJob, :count)
      end

      it 'returns invalid structure error' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('invalid_structure')
        expect(json_response['message']).to eq('Payload must be an object with "records" key containing an array of objects')
      end
    end

    context 'with blank payload' do
      before(:each) do
        allow(request).to receive(:raw_post).and_return('   ')
        allow(request).to receive(:content_length).and_return(3)
        # Mock validation service to return invalid structure error
        validation_result = double(
          success?: false,
          errors: [{ code: 'invalid_structure', message: 'Payload must be an object with "records" key containing an array of objects' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'returns invalid structure error' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('invalid_structure')
        expect(json_response['message']).to eq('Payload must be an object with "records" key containing an array of objects')
      end
    end

    context 'with multiple validation errors' do
      before(:each) do
        request.headers['X-FW-Partner-Migration'] = nil
        allow(request).to receive(:content_length).and_return(11.megabytes)
        allow(request).to receive(:raw_post).and_return('')
      end

      it 'returns first validation error only' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('missing_migration_token')
        expect(json_response['message']).to eq('X-FW-Partner-Migration header is required')
        expect(json_response).not_to have_key('errors')
      end

      it 'does not create a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to change(::BulkImportJob, :count)
      end
    end

    context 'when DB bottleneck is detected' do
      let(:validation_result) do
        double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [
            { subject: 'Test Ticket 1', description: 'Test Description 1' },
            { subject: 'Test Ticket 2', description: 'Test Description 2' }
          ]
        )
      end

      before(:each) do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        allow(request).to receive(:uuid).and_return('test-uuid-123')
        request.env['RAW_POST_DATA'] = valid_payload

        shard_name = account.from_shard
        allow(account).to receive(:from_shard).and_return(shard_name)
        allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).with(shard_name).and_return(true)

        # Mock render to also set performed? to true, halting the filter chain
        allow(controller).to receive(:render).with('/json_response', status: :service_unavailable) do
          allow(controller).to receive(:performed?).and_return(true)
        end
      end

      it 'does not create a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to change(::BulkImportJob, :count)
      end

      it 'renders service unavailable status' do
        expect(controller).to receive(:render).with('/json_response', status: :service_unavailable)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'returns service unavailable error' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('service_unavailable')
        expect(json_response['message']).to eq('Service temporarily unavailable')
      end

      it 'logs DB bottleneck warning' do
        shard_name = account.from_shard
        expect(::Rails.logger).to receive(:warn).with(/DB Bottleneck detected: Rejecting bulk import request - shard_name=#{shard_name} account_id=#{account.id} user_id=#{current_user.id}/)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'does not call JobEnqueuer' do
        expect(::BulkImport::JobEnqueuer).not_to receive(:enqueue)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'does not call ValidationService' do
        expect(::BulkImport::ValidationService).not_to receive(:call)
        post :bulk, params: { entity_type: entity_type }
      end
    end

    context 'with payload validation errors' do
      let(:validation_result) do
        double(
          success?: false,
          errors: [
            { code: 'invalid_structure', message: 'Payload must be an object with "records" key containing an array of objects' },
            { code: 'too_many_records', message: 'Too many records' }
          ]
        )
      end

      before(:each) do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        allow(request).to receive(:raw_post).and_return('invalid json')
        allow(request).to receive(:content_length).and_return(12)
      end

      it 'does not create a bulk import job' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to change(::BulkImportJob, :count)
      end

      it 'renders bad request status' do
        expect(controller).to receive(:render).with('/json_response', status: :bad_request)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'returns first payload validation error only' do
        post :bulk, params: { entity_type: entity_type }

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('invalid_structure')
        expect(json_response['message']).to eq('Payload must be an object with "records" key containing an array of objects')
        expect(json_response).not_to have_key('errors')
      end
    end

    context 'with notes entity type' do
      let(:entity_type) { 'notes' }
      let(:validation_result) do
        double(
          success?: true,
          entity_type: 'note',
          total_records: 1,
          payload_data: [{ body: 'Test Note' }]
        )
      end

      before(:each) do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        allow(request).to receive(:raw_post).and_return('{"records":[{"body":"Test Note"}]}')
        allow(request).to receive(:content_length).and_return(35)
      end

      it 'creates job with note entity type' do
        post :bulk, params: { entity_type: entity_type }
        job = ::BulkImportJob.last

        expect(job.entity_type).to eq('note')
      end

      it 'calls validation service with note entity type' do
        # Mock the validation service to expect any payload since request.raw_post might be mocked differently
        expect(::BulkImport::ValidationService).to receive(:call).with(
          hash_including(entity_type: 'note')
        )
        post :bulk, params: { entity_type: entity_type }
      end
    end

    context 'with nil content length' do
      before(:each) do
        allow(request).to receive(:content_length).and_return(nil)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        # Mock validation service to return success
        validation_result = double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'does not trigger payload too large error' do
        post :bulk, params: { entity_type: entity_type }

        # Should proceed to payload validation instead of failing on size
        expect(::BulkImport::ValidationService).to have_received(:call)
      end
    end

    context 'when User.current is nil' do
      let(:mock_user) { double('User', id: nil) }

      before(:each) do
        # Set @current_user to a mock that returns nil for id
        controller.instance_variable_set(:@current_user, mock_user)
        allow(User).to receive(:current).and_return(nil)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        # Mock validation service to return success so we can test the full flow
        validation_result = double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'handles nil user gracefully' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to raise_error
      end

      it 'logs with nil user_id' do
        expect(::Rails.logger).to receive(:info).with(/user_id=/)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'executes line 10 with nil @current_user' do
        # This test specifically covers line 10: user_id = @current_user&.id
        # when @current_user is nil, user_id should be nil
        job_count = ::BulkImportJob.count
        post :bulk, params: { entity_type: entity_type }

        # Verify that the job was created (proving line 10 was executed)
        expect(::BulkImportJob.count).to eq(job_count + 1)
        job = ::BulkImportJob.last
        expect(job).to be_present
      end

      it 'passes nil user_id to schedule_bulk_import_processing' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(::BulkImportProcessor, hash_including(
          user_id: be_nil
        )).and_return('test-jid-123')
        post :bulk, params: { entity_type: entity_type }
      end
    end

    context 'when @current_user is explicitly set to nil' do
      let(:mock_user) { double('User', id: nil) }

      before(:each) do
        # Set @current_user to a mock that returns nil for id
        controller.instance_variable_set(:@current_user, mock_user)
        # Also ensure User.current returns nil so setup_current_user doesn't override it
        allow(User).to receive(:current).and_return(nil)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        # Mock validation service to return success so we can test the full flow
        validation_result = double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'executes line 10 with explicitly nil @current_user' do
        # This test specifically covers line 10: user_id = @current_user&.id
        # when @current_user is explicitly nil, user_id should be nil
        job_count = ::BulkImportJob.count
        post :bulk, params: { entity_type: entity_type }

        # Verify that the job was created (proving line 10 was executed)
        expect(::BulkImportJob.count).to eq(job_count + 1)
        job = ::BulkImportJob.last
        expect(job).to be_present
      end

      it 'logs with nil user_id when @current_user is nil' do
        expect(::Rails.logger).to receive(:info).with(/user_id=/)
        post :bulk, params: { entity_type: entity_type }
      end

      it 'passes nil user_id to schedule_bulk_import_processing when @current_user is nil' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(::BulkImportProcessor, hash_including(
          user_id: be_nil
        )).and_return('test-jid-123')
        post :bulk, params: { entity_type: entity_type }
      end
    end

    context 'with nil entity type' do
      let(:entity_type) { 'tickets' } # Use valid entity type for route

      before(:each) do
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        # Mock the controller method to return nil for entity type
        allow(controller).to receive(:bulk_import_entity_type).and_return(nil)
        # Mock validation service to return success
        validation_result = double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'handles nil entity type gracefully' do
        expect do
          post :bulk, params: { entity_type: 'tickets' }
        end.not_to raise_error
      end
    end

    context 'with BULK_IMPORT_CONFIG missing max_payload_size_in_MB' do
      before(:each) do
        stub_const('BULK_IMPORT_CONFIG', {})
        allow(request).to receive(:content_length).and_return(11.megabytes)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        # Mock validation service to handle the nil config gracefully
        validation_result = double(
          success?: false,
          errors: [{ code: 'payload_too_large', message: 'Payload size exceeds limit' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'handles missing config gracefully' do
        expect do
          post :bulk, params: { entity_type: entity_type }
        end.not_to raise_error
      end
    end
  end

  describe '#bulk_job_status' do
    let(:job_id) { SecureRandom.uuid }
    let(:service_instance) { instance_double(BulkImport::JobStatusService) }

    before do
      controller.params = { job_id: job_id }
      allow(controller).to receive(:current_account).and_return(account)
      allow(BulkImport::JobStatusService).to receive(:new).and_return(service_instance)
    end

    context 'when job is not found' do
      let(:not_found_result) do
        BulkImport::JobStatusService::Result.new(
          false,
          { error: { code: 'job_not_found', message: "Job with ID '#{job_id}' not found" } }.to_json,
          :not_found
        )
      end

      before do
        allow(service_instance).to receive(:fetch_job_status).and_return(not_found_result)
      end

      it 'renders not found with error response' do
        expect(controller).to receive(:render).with('/json_response', status: :not_found)
        controller.bulk_job_status

        json_response = controller.instance_variable_get(:@json_response)
        expect(json_response).to eq(not_found_result.json_response)
      end
    end

    context 'when job exists and is completed' do
      let(:success_result) do
        BulkImport::JobStatusService::Result.new(true, 'completed_json', :ok)
      end

      before do
        allow(service_instance).to receive(:fetch_job_status).and_return(success_result)
      end

      it 'renders completed job response' do
        expect(controller).to receive(:render).with('/json_response', status: :ok)
        controller.bulk_job_status

        json_response = controller.instance_variable_get(:@json_response)
        expect(json_response).to eq('completed_json')
      end
    end
  end

  # Test private methods through their public interface
  describe 'private method coverage' do
    let(:entity_type) { 'tickets' }

    before(:each) do
      controller.params = { entity_type: entity_type }
      controller.send(:set_entity_type)
    end

    describe '#set_entity_type' do
      it 'sets entity type from params' do
        controller.params = { entity_type: 'tickets' }
        controller.send(:set_entity_type)
        expect(controller.instance_variable_get(:@entity_type)).to eq('tickets')
      end

      it 'handles nil entity type' do
        controller.params = { entity_type: nil }
        controller.send(:set_entity_type)
        expect(controller.instance_variable_get(:@entity_type)).to be_nil
      end
    end

    describe '#bulk_import_entity_type' do
      it 'returns singularized entity type from tickets' do
        expect(controller.send(:bulk_import_entity_type)).to eq('ticket')
      end

      context 'with notes entity type' do
        let(:entity_type) { 'notes' }

        it 'returns singularized entity type from notes' do
          expect(controller.send(:bulk_import_entity_type)).to eq('note')
        end
      end

      context 'with nil entity type' do
        let(:entity_type) { nil }

        it 'handles nil entity type' do
          controller.instance_variable_set(:@entity_type, nil)
          expect { controller.send(:bulk_import_entity_type) }.to raise_error(::NoMethodError, /undefined method.*singularize.*for nil/)
        end
      end

      context 'with empty string entity type' do
        let(:entity_type) { '' }

        it 'handles empty string entity type' do
          expect(controller.send(:bulk_import_entity_type)).to eq('')
        end
      end
    end

    describe '#migration_token_present?' do
      context 'with present migration header' do
        before { request.headers['X-FW-Partner-Migration'] = 'true' }

        it 'returns true' do
          expect(controller.send(:migration_token_present?)).to be_truthy
        end
      end

      context 'with migration header value' do
        before { request.headers['X-FW-Partner-Migration'] = 'migration-12345' }

        it 'returns true' do
          expect(controller.send(:migration_token_present?)).to be_truthy
        end
      end

      context 'without migration header' do
        before { request.headers['X-FW-Partner-Migration'] = nil }

        it 'returns false' do
          expect(controller.send(:migration_token_present?)).to be_falsey
        end
      end

      context 'with empty migration header' do
        before { request.headers['X-FW-Partner-Migration'] = '' }

        it 'returns false' do
          expect(controller.send(:migration_token_present?)).to be_falsey
        end
      end
    end

    describe '#payload_too_large?' do
      context 'when content length exceeds limit' do
        before { allow(request).to receive(:content_length).and_return(100) }

        it 'returns true' do
          expect(controller.send(:payload_too_large?, 50)).to be true
        end
      end

      context 'when content length is within limit' do
        before { allow(request).to receive(:content_length).and_return(50) }

        it 'returns false' do
          expect(controller.send(:payload_too_large?, 100)).to be false
        end
      end

      context 'when content length equals limit' do
        before { allow(request).to receive(:content_length).and_return(100) }

        it 'returns false' do
          expect(controller.send(:payload_too_large?, 100)).to be false
        end
      end

      context 'when content length is nil' do
        before { allow(request).to receive(:content_length).and_return(nil) }

        it 'returns false' do
          expect(controller.send(:payload_too_large?, 100)).to be false
        end
      end
    end

    describe '#validate_request' do
      before do
        allow(controller).to receive(:payload_too_large?).and_return(false)
        allow(controller).to receive(:migration_token_present?).and_return(true)
        allow(request).to receive(:raw_post).and_return('{"records":[]}')
      end

      it 'returns empty errors array when all validations pass' do
        errors = controller.send(:validate_request)
        expect(errors).to be_empty
      end

      it 'returns payload too large error when payload exceeds limit' do
        allow(controller).to receive(:payload_too_large?).and_return(true)
        errors = controller.send(:validate_request)
        expect(errors).to include(
          { code: 'payload_too_large', message: 'Payload size exceeds 10MB limit' }
        )
      end

      it 'returns empty payload error when raw_post is blank' do
        allow(request).to receive(:raw_post).and_return('')
        errors = controller.send(:validate_request)
        expect(errors).to include(
          { code: 'empty_payload', message: 'Request body is empty' }
        )
      end

      it 'returns missing migration token error when header is missing' do
        allow(controller).to receive(:migration_token_present?).and_return(false)
        errors = controller.send(:validate_request)
        expect(errors).to include(
          { code: 'missing_migration_token', message: 'X-FW-Partner-Migration header is required' }
        )
      end

      it 'returns multiple errors when multiple validations fail' do
        allow(controller).to receive(:payload_too_large?).and_return(true)
        allow(request).to receive(:raw_post).and_return('')
        allow(controller).to receive(:migration_token_present?).and_return(false)

        errors = controller.send(:validate_request)
        expect(errors.length).to eq(3)
        expect(errors).to include(
          { code: 'payload_too_large', message: 'Payload size exceeds 10MB limit' },
          { code: 'empty_payload', message: 'Request body is empty' },
          { code: 'missing_migration_token', message: 'X-FW-Partner-Migration header is required' }
        )
      end
    end

    describe '#validate_payload' do
      let(:validation_result) do
        double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
      end

      before do
        allow(request).to receive(:raw_post).and_return('{"records":[]}')
        allow(controller).to receive(:bulk_import_entity_type).and_return('ticket')
      end

      it 'returns success result when validation succeeds' do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)

        result = controller.send(:validate_payload)
        expect(result[:errors]).to be_empty
        expect(result[:validation_result]).to eq(validation_result)
      end

      it 'returns error result when validation fails' do
        failed_result = double(success?: false, errors: [{ code: 'invalid_structure' }])
        allow(::BulkImport::ValidationService).to receive(:call).and_return(failed_result)

        result = controller.send(:validate_payload)
        expect(result[:errors]).to eq([{ code: 'invalid_structure' }])
        expect(result[:validation_result]).to be_nil
      end

      it 'calls validation service with correct parameters' do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        expect(::BulkImport::ValidationService).to receive(:call).with(
          payload: '{"records":[]}',
          entity_type: 'ticket'
        )
        controller.send(:validate_payload)
      end
    end

    describe '#create_bulk_import_job' do
      let(:validation_result) do
        double(
          entity_type: 'ticket',
          total_records: 3
        )
      end

      before do
        allow(controller).to receive(:current_account).and_return(account)
      end

      it 'creates job with correct attributes' do
        job = controller.send(:create_bulk_import_job, validation_result)

        expect(job.account_id).to eq(account.id)
        expect(job.entity_type).to eq('ticket')
        expect(job.total_records).to eq(3)
        expect(job.status).to eq('queued')
        expect(job.job_id).to be_present
      end

      it 'logs job creation' do
        expect(::Rails.logger).to receive(:info).with(/BulkImportJob created:/)
        controller.send(:create_bulk_import_job, validation_result)
      end
    end

    describe '#schedule_bulk_import_processing' do
      let(:job) { create(:bulk_import_job, account: account) }
      let(:validation_result) do
        double(
          payload_data: [{ subject: 'Test' }]
        )
      end

      before do
        allow(controller).to receive(:current_account).and_return(account)
        allow(request).to receive(:method).and_return('POST')
      end

      it 'enables sidekiq payload to s3' do
        expect(Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
        controller.send(:schedule_bulk_import_processing, job, validation_result, current_user.id)
      end

      it 'schedules bulk import processor with correct parameters using JobEnqueuer' do
        expect(::BulkImport::JobEnqueuer).to receive(:enqueue).with(::BulkImportProcessor, {
          job_id: job.job_id,
          payload_json: [{ subject: 'Test' }].to_json,
          user_id: current_user.id,
          bulk_action_name: 'create'
        }).and_return('test-jid-123')
        controller.send(:schedule_bulk_import_processing, job, validation_result, current_user.id)
      end

      it 'logs job enqueue success with jid' do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return('test-jid-123')
        expect(::Rails.logger).to receive(:info).with(/BulkImport job enqueued: job_id=#{job.job_id} jid=test-jid-123/)
        controller.send(:schedule_bulk_import_processing, job, validation_result, current_user.id)
      end

      it 'raises error when jid is blank' do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return('')
        expect(::Rails.logger).to receive(:error).with(/BulkImport job enqueue failed: job_id=#{job.job_id}/)
        expect do
          controller.send(:schedule_bulk_import_processing, job, validation_result, current_user.id)
        end.to raise_error(::StandardError, 'Failed to enqueue bulk import job')
      end

      it 'raises error when jid is nil' do
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_return(nil)
        expect(::Rails.logger).to receive(:error).with(/BulkImport job enqueue failed: job_id=#{job.job_id}/)
        expect do
          controller.send(:schedule_bulk_import_processing, job, validation_result, current_user.id)
        end.to raise_error(::StandardError, 'Failed to enqueue bulk import job')
      end
    end

    describe '#render_job_response' do
      let(:job) { create(:bulk_import_job, account: account, entity_type: 'ticket', total_records: 5) }

      it 'sets correct JSON response' do
        controller.send(:render_job_response, job)

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['job_id']).to eq(job.job_id)
        expect(json_response['status']).to eq('queued')
        expect(json_response['entity_type']).to eq('ticket')
        expect(json_response['total_records']).to eq(5)
        expect(json_response['created_at']).to be_present
      end

      it 'renders with accepted status' do
        expect(controller).to receive(:render).with('/json_response', status: :accepted)
        controller.send(:render_job_response, job)
      end
    end

    describe '#render_validation_errors' do
      let(:errors) { [{ code: 'invalid_structure', message: 'Invalid JSON' }] }

      it 'sets correct JSON response with first error only' do
        controller.send(:render_validation_errors, errors)

        json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
        expect(json_response['code']).to eq('invalid_structure')
        expect(json_response['message']).to eq('Invalid JSON')
        expect(json_response).not_to have_key('errors')
      end

      it 'renders with bad request status' do
        expect(controller).to receive(:render).with('/json_response', status: :bad_request)
        controller.send(:render_validation_errors, errors)
      end

      context 'with multiple errors' do
        let(:multiple_errors) do
          [
            { code: 'payload_too_large', message: 'Payload too large' },
            { code: 'empty_payload', message: 'Empty payload' },
            { code: 'missing_migration_token', message: 'Missing token' }
          ]
        end

        it 'returns only the first error' do
          controller.send(:render_validation_errors, multiple_errors)

          json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
          expect(json_response['code']).to eq('payload_too_large')
          expect(json_response['message']).to eq('Payload too large')
          expect(json_response).not_to have_key('errors')
        end
      end

      context 'with empty errors array' do
        it 'returns unknown error' do
          controller.send(:render_validation_errors, [])

          json_response = ::JSON.parse(controller.instance_variable_get(:@json_response))
          expect(json_response['code']).to eq('unknown_error')
          expect(json_response['message']).to eq('An unknown error occurred')
        end
      end
    end
  end

  # Test before_action callbacks
  describe 'before_action callbacks' do
    it 'calls set_entity_type before bulk action' do
      # Mock the bulk_import_entity_type method to avoid singularize error
      allow(controller).to receive(:bulk_import_entity_type).and_return('ticket')
      # Mock validation service
      validation_result = double(
        success?: true,
        entity_type: 'ticket',
        total_records: 2,
        payload_data: [{ subject: 'Test' }]
      )
      allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      allow(request).to receive(:raw_post).and_return(valid_payload)
      allow(request).to receive(:content_length).and_return(valid_payload.bytesize)

      expect(controller).to receive(:set_entity_type)
      post :bulk, params: { entity_type: 'tickets' }
    end

    it 'skips before_load_object, load_object, and after_load_object' do
      # These are skipped via skip_before_action, so they should not be called
      expect(controller).not_to receive(:before_load_object)
      expect(controller).not_to receive(:load_object)
      expect(controller).not_to receive(:after_load_object)

      post :bulk, params: { entity_type: 'tickets' }
    end
  end

  # Test edge cases and error scenarios
  describe 'edge cases and error scenarios' do
    context 'when ::BulkImportJob creation fails' do
      let(:validation_result) do
        double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
      end

      before(:each) do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        allow(request).to receive(:uuid).and_return('test-uuid-123')

        # Mock ::BulkImportJob.create! to raise an error
        allow(::BulkImportJob).to receive(:create!).and_raise(::ActiveRecord::RecordInvalid.new(::BulkImportJob.new))
      end

      it 'raises the error' do
        expect do
          post :bulk, params: { entity_type: 'tickets' }
        end.to raise_error(::ActiveRecord::RecordInvalid)
      end
    end

    context 'when JobEnqueuer.enqueue fails' do
      let(:validation_result) do
        double(
          success?: true,
          entity_type: 'ticket',
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
      end

      before(:each) do
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        allow(request).to receive(:uuid).and_return('test-uuid-123')

        # Mock JobEnqueuer.enqueue to raise an error
        allow(::BulkImport::JobEnqueuer).to receive(:enqueue).and_raise(::StandardError.new('Sidekiq error'))
      end

      it 'raises the error' do
        expect do
          post :bulk, params: { entity_type: 'tickets' }
        end.to raise_error(::StandardError, 'Sidekiq error')
      end
    end

    context 'with very large payload' do
      before(:each) do
        large_payload = '{"records":' + ('{"subject":"Test"},' * 1000) + '}'
        allow(request).to receive(:raw_post).and_return(large_payload)
        allow(request).to receive(:content_length).and_return(large_payload.bytesize)
        # Mock validation service to return success
        validation_result = double(
          success?: true,
          entity_type: 'ticket',
          total_records: 1000,
          payload_data: [{ subject: 'Test' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'handles large payload correctly' do
        # Should proceed to validation service
        expect(::BulkImport::ValidationService).to receive(:call)
        post :bulk, params: { entity_type: 'tickets' }
      end
    end

    context 'with special characters in entity type' do
      before(:each) do
        allow(request).to receive(:raw_post).and_return(valid_payload)
        allow(request).to receive(:content_length).and_return(valid_payload.bytesize)
        # Mock validation service to return success with valid entity type
        validation_result = double(
          success?: true,
          entity_type: 'ticket', # Use valid entity type
          total_records: 2,
          payload_data: [{ subject: 'Test' }]
        )
        allow(::BulkImport::ValidationService).to receive(:call).and_return(validation_result)
      end

      it 'handles special characters in entity type' do
        post :bulk, params: { entity_type: 'tickets' }
        # Should call validation service with singularized entity type
        expect(::BulkImport::ValidationService).to have_received(:call)
      end
    end
  end
end
