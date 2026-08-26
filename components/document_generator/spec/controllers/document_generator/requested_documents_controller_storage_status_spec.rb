# frozen_string_literal: true
require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

describe DocumentGenerator::RequestedDocumentsController, type: :controller do
  routes { DocumentGenerator::Engine.routes }
  include WorkspaceHelper
  include DocumentGeneratorHelper
  before do
    setup
    stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
    allow(controller).to receive(:check_privilege).and_return(true)
    allow(controller).to receive(:api_current_user).and_return(@agent)
  end

  def setup
    super
    @account.reload
    @agent.make_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  let(:requested_document) do
    @document_template = build_doc_template({ attachment: true, workspace_id: @primary_ws.display_id })
    @document_template.build_form(name: 'Test Form', account_id: @account.id).save!
    @catalog_item = build_catalog_item(workspace_id: @primary_ws.display_id, template_id: @document_template.id)
    @requested_item = build_requested_item(workspace_id: @primary_ws.display_id, catalog_item_id: @catalog_item.id)
    build_requested_document(template_id: @document_template.id, user_id: @agent.id, requested_item_id: @requested_item.id, active: true, status: :signature_awaiting)
  end

  describe 'PATCH #update_storage_status' do
    context 'with valid upload_success request' do
      let(:valid_success_params) do
        {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
      end

      it 'updates storage_status and meta successfully' do
        patch :update_storage_status, format: :json, params: valid_success_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.storage_status).to eq('upload_success')
        expect(requested_document.meta['storage_meta']['actual_storage_path']).to eq(valid_success_params[:actual_storage_path])
        expect(requested_document.meta['storage_meta']).not_to have_key('error_code')
      end

      it 'clears previous error_code when upload succeeds' do
        # Setup document with previous error
        requested_document.update!(
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
          meta: { 'storage_meta' => { 'error_code' => 'PREVIOUS_ERROR' } }
        )
        patch :update_storage_status, format: :json, params: valid_success_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.storage_status).to eq('upload_success')
        expect(requested_document.meta['storage_meta']['actual_storage_path']).to eq(valid_success_params[:actual_storage_path])
        expect(requested_document.meta['storage_meta']).not_to have_key('error_code')
      end

      it 'preserves other meta fields' do
        # Setup document with other meta
        requested_document.update!(
          meta: {
            'signature_meta' => { 'signed_by' => 'user123' },
            'other_field' => 'preserved'
          }
        )
        patch :update_storage_status, format: :json, params: valid_success_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.meta['signature_meta']['signed_by']).to eq('user123')
        expect(requested_document.meta['other_field']).to eq('preserved')
        expect(requested_document.meta['storage_meta']['actual_storage_path']).to eq(valid_success_params[:actual_storage_path])
      end
    end

    context 'with valid upload_failed request' do
      let(:valid_failed_params) do
        {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
          error_code: 'TIMEOUT_ERROR'
        }
      end

      it 'updates storage_status and meta successfully' do
        patch :update_storage_status, format: :json, params: valid_failed_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.storage_status).to eq('upload_failed')
        expect(requested_document.meta['storage_meta']['error_code']).to eq(valid_failed_params[:error_code])
        expect(requested_document.meta['storage_meta']).not_to have_key('actual_storage_path')
      end

      it 'clears previous actual_storage_path when upload fails' do
        # Setup document with previous success
        requested_document.update!(
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
          meta: { 'storage_meta' => { 'actual_storage_path' => Faker::Internet.url(scheme: 'https') + '/doc.pdf' } }
        )
        patch :update_storage_status, format: :json, params: valid_failed_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.storage_status).to eq('upload_failed')
        expect(requested_document.meta['storage_meta']['error_code']).to eq(valid_failed_params[:error_code])
        expect(requested_document.meta['storage_meta']).not_to have_key('actual_storage_path')
      end
    end

    context 'with invalid storage_status' do
      it 'returns bad request for invalid status' do
        invalid_params = {
          storage_status: 'invalid_status',
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['errors'][0]['message']).to eq('Invalid storage status')
      end

      it 'returns bad request for missing storage_status' do
        invalid_params = {
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
        body = JSON.parse(response.body)
        expect(body['errors'][0]['message']).to eq('Invalid storage status')
      end

      it 'returns bad request for empty storage_status' do
        invalid_params = {
          storage_status: '',
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['errors'][0]['message']).to eq('Invalid storage status')
      end
    end

    context 'validate_required_fields' do
      context 'when required fields are missing' do
        it 'returns bad request when actual_storage_path is missing for upload_success' do
          invalid_params = {
            storage_status: Catalog::RequestedDocument::storage_statuses.invert[1]
          }
          patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:bad_request)
          body = JSON.parse(response.body)
          expect(body['errors'][0]['message']).to eq('actual_storage_path is required for upload success')
        end

        it 'returns bad request when actual_storage_path is empty for upload_success' do
          invalid_params = {
            storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
            actual_storage_path: ''
          }
          patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:bad_request)
          body = JSON.parse(response.body)
          expect(body['errors'][0]['message']).to eq('actual_storage_path is required for upload success')
        end

        it 'returns bad request when error_code is missing for upload_failed' do
          invalid_params = {
            storage_status: Catalog::RequestedDocument::storage_statuses.invert[0]
          }
          patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:bad_request)
          body = JSON.parse(response.body)
          expect(body['errors'][0]['message']).to eq('error_code is required for upload failure')
        end

        it 'returns bad request when error_code is empty for upload_failed' do
          invalid_params = {
            storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
            error_code: ''
          }
          patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:bad_request)
          body = JSON.parse(response.body)
          expect(body['errors'][0]['message']).to eq('error_code is required for upload failure')
        end

        it 'returns true for validate_required_fields when storage_status is not upload_success or upload_failed' do
          result = DocumentGenerator::Services::DocumentStorageStatusUpdate.new(
            document: requested_document,
            storage_status: 'some_other_status',
            storage_meta: {}
          ).send(:validate_required_fields)
          expect(result).to be_truthy
        end
      end

      context 'when required fields are present' do
        it 'passes validation for upload_success with actual_storage_path present' do
          valid_params = {
            storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
            actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
          }
          patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:ok)
          requested_document.reload
          expect(requested_document.storage_status).to eq('upload_success')
        end

        it 'passes validation for upload_failed with error_code present' do
          valid_params = {
            storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
            error_code: 'STORAGE_ERROR'
          }
          patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:ok)
          requested_document.reload
          expect(requested_document.storage_status).to eq('upload_failed')
        end

        it 'passes validation when upload_success has non-blank actual_storage_path' do
          valid_params = {
            storage_status: 'upload_success',
            actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
          }
          patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:ok)
        end

        it 'passes validation when upload_failed has non-blank error_code' do
          valid_params = {
            storage_status: 'upload_failed',
            error_code: 'TIMEOUT'
          }
          patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'with invalid document id' do
      it 'returns 404 for non-existent document' do
        valid_params = {
          storage_status: 'upload_success',
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        patch :update_storage_status, format: :json, params: valid_params.merge(id: 999999)
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'enum validation' do
      it 'accepts valid storage_status values' do
        # Test upload_success
        success_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/success.pdf'
        }
        patch :update_storage_status, format: :json, params: success_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        # Test upload_failed
        failed_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
          error_code: 'TEST_ERROR'
        }
        patch :update_storage_status, format: :json, params: failed_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
      end

      it 'validates against the model enum' do
        # Verify we're using the actual enum values from the model
        expect(Catalog::RequestedDocument.storage_statuses).to include('upload_success' => 1)
        expect(Catalog::RequestedDocument.storage_statuses).to include('upload_failed' => 0)
      end
    end

    context 'field type validation' do
      it 'returns bad request when error_code is not a string (integer)' do
        invalid_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
          error_code: 12345
        }
        patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['errors'][0]['message']).to eq('error_code must be a string')
      end

      it 'returns bad request when actual_storage_path is not a string (integer)' do
        invalid_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
          actual_storage_path: 12345
        }
        patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['errors'][0]['message']).to eq('actual_storage_path must be a string')
      end

      it 'accepts valid string types for error_code' do
        valid_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[0],
          error_code: 'STORAGE_ERROR'
        }
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
      end

      it 'accepts valid string types for actual_storage_path' do
        valid_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
      end
    end

    context 'build_storage_meta_hash' do
      it 'builds correct meta for upload_success' do
        actual_storage_path = Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        valid_params = {
          storage_status: 'upload_success',
          actual_storage_path: actual_storage_path
        }
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.meta['storage_meta']).to eq({ 'actual_storage_path' => actual_storage_path })
        expect(requested_document.meta['storage_meta']).not_to have_key('error_code')
      end

      it 'builds correct meta for upload_failed' do
        valid_params = {
          storage_status: 'upload_failed',
          error_code: 'TIMEOUT_ERROR'
        }
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        requested_document.reload
        expect(requested_document.meta['storage_meta']).to eq({ 'error_code' => 'TIMEOUT_ERROR' })
        expect(requested_document.meta['storage_meta']).not_to have_key('actual_storage_path')
      end

      it 'handles case when storage_status is not upload_success or upload_failed' do
        service = DocumentGenerator::Services::DocumentStorageStatusUpdate.new(
          document: requested_document,
          storage_status: 'some_other_status',
          storage_meta: {}
        )
        result = service.call
        expect(result).to be_failure
      end

      it 'returns true for build_storage_meta_hash when storage_status is not upload_success or upload_failed' do
        result = DocumentGenerator::Services::DocumentStorageStatusUpdate.new(
          document: requested_document,
          storage_status: 'some_other_status',
          storage_meta: {}
        ).send(:build_storage_meta_hash)
        expect(result).to be_nil
      end
    end

    context 'error handling' do
      it 'handles StandardError during update and calls ErrorHandler' do
        valid_params = {
          storage_status: 'upload_success',
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        allow_any_instance_of(Catalog::RequestedDocument).to receive(:update).and_raise(StandardError.new('Database error'))
        expect(Result::ErrorHandler).to receive(:call).with(
          instance_of(StandardError),
          silent: true,
          context: 'DocumentStorageStatusUpdate'
        ).and_call_original
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:internal_server_error)
      end

      it 'returns failure result when exception is raised' do
        valid_params = {
          storage_status: 'upload_failed',
          error_code: 'TIMEOUT'
        }
        allow_any_instance_of(Catalog::RequestedDocument).to receive(:update).and_raise(StandardError.new('Test error'))
        allow(Result::ErrorHandler).to receive(:call).and_return(Result.failure([Result::Error.new(code: :internal_error, details: 'Test error')]))
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:internal_server_error)
      end

      it 'logs error with correct context when exception occurs' do
        valid_params = {
          storage_status: 'upload_success',
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        error = StandardError.new('Update failed')
        allow_any_instance_of(Catalog::RequestedDocument).to receive(:update).and_raise(error)
        expect(Result::ErrorHandler).to receive(:call).with(
          error,
          silent: true,
          context: 'DocumentStorageStatusUpdate'
        ).and_call_original
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
      end
    end

    context 'response format' do
      it 'returns empty body on success' do
        valid_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1],
          actual_storage_path: Faker::Internet.url(scheme: 'https') + '/doc.pdf'
        }
        patch :update_storage_status, format: :json, params: valid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')
      end

      it 'returns structured error response on validation failure' do
        invalid_params = {
          storage_status: Catalog::RequestedDocument::storage_statuses.invert[1]  # Missing required actual_storage_path
        }
        patch :update_storage_status, format: :json, params: invalid_params.merge(id: requested_document.id)
        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to include('application/json')
        body = JSON.parse(response.body)
        expect(body).to have_key('errors')
        expect(body['errors']).to be_an(Array)
      end
    end
  end

  after do
    # Clean up any created documents
    @document&.destroy
  end
end
