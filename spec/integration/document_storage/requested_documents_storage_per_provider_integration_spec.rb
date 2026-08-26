# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Integration tests for requested document storage behaviour (public v2 API) per storage provider.
# Same behaviour for every document storage provider (SharePoint, Box, Google Drive, etc.).
# Add new providers in spec/support/document_storage_provider_registry.rb; these examples run automatically.
#
# Endpoints:
#   GET  /api/v2/documents?ids=...&include=storage_meta
#   PATCH /api/v2/requested_documents/:id/storage_status
#
RSpec.describe 'Requested Document Storage (per provider)', type: :request do
  include DocumentGeneratorHelper
  include Integration::DocumentStorage::RequestedDocumentStorageApiHelper
  include Integration::DocumentStorage::MarketplaceStubHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:auth_headers) { { 'Authorization' => generate_authorization_header(user) } }
  let(:workspace_id) { Account.current.workspaces.visible.first&.display_id || Workspace.primary_workspace&.display_id }

  before do
    make_account_current
    @account = Account.current
    user&.make_current
    headers['Authorization'] = generate_authorization_header(user) if user
    ensure_storage_provider_extension_ids
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {}) if defined?(WebMock)
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv) if defined?(WebMock)
  end

  # Build one requested document for the account; reused per example that needs it.
  def build_requested_document_for_storage(provider_name:, app_id:)
    template = build_doc_template({ attachment: true })
    requested_item = DocumentDataGenerator.create_minimal_requested_item(workspace_id: workspace_id || 1)
    doc = DocumentDataGenerator.build_requested_document(
      template_id: template.id,
      user_id: user.id,
      requested_item_id: requested_item.id,
      active: true,
      status: :signature_awaiting
    )
    doc.save!
    doc.update!(storage_app_id: app_id)
    doc
  end

  describe 'PATCH /api/v2/requested_documents/:id/storage_status (per storage provider)' do
    DocumentStorageProviderRegistry.all.each do |provider_name|
      app_id = DocumentStorageProviderRegistry.app_id_for(provider_name)
      next if app_id.blank?

      context "when document has storage_app_id for #{provider_name}" do
        before { stub_storage_apps_for_provider(provider_name) }

        it 'accepts upload_success with actual_storage_path', testID: 'FS-355614' do
          skip 'No user or workspace' if user.blank? || workspace_id.blank?
          doc = build_requested_document_for_storage(provider_name: provider_name, app_id: app_id)

          expected_path = Faker::Internet.url(scheme: 'https') + "/storage/#{provider_name}/doc-123.pdf"
          patch_body = update_requested_document_storage_status(
            document_id: doc.id,
            storage_status: 'upload_success',
            actual_storage_path: expected_path,
            headers: auth_headers
          )

          expect(response).to have_http_status(:ok)
          expect(patch_body['success']).to eq(true)

          idx_body = list_documents_with_storage_meta(ids: doc.id, headers: auth_headers)
          expect(response).to have_http_status(:ok)
          doc_json = idx_body['documents'].first
          expect(doc_json['storage_meta']['storage_status']).to eq('upload_success')
          expect(doc_json['storage_meta']['storage_file_path']).to eq(expected_path)
        end

        it 'accepts upload_failed with error_code', testID: %w[FS-355614 TC-61821519] do
          skip 'No user or workspace' if user.blank? || workspace_id.blank?
          doc = build_requested_document_for_storage(provider_name: provider_name, app_id: app_id)

          patch_body = update_requested_document_storage_status(
            document_id: doc.id,
            storage_status: 'upload_failed',
            error_code: 'STORAGE_TIMEOUT',
            headers: auth_headers
          )

          expect(response).to have_http_status(:ok)
          expect(patch_body['success']).to eq(true)

          idx_body = list_documents_with_storage_meta(ids: doc.id, headers: auth_headers)
          expect(response).to have_http_status(:ok)
          doc_json = idx_body['documents'].first
          expect(doc_json['storage_meta']['storage_status']).to eq('upload_failed')
        end
      end
    end
  end

  describe 'GET /api/v2/documents with include=storage_meta (per storage provider)' do
    DocumentStorageProviderRegistry.all.each do |provider_name|
      app_id = DocumentStorageProviderRegistry.app_id_for(provider_name)
      next if app_id.blank?

      context "when document has storage_app_id for #{provider_name}" do
        before { stub_storage_apps_for_provider(provider_name) }

        it "returns storage_meta with storage_app_name for #{provider_name}", testID: 'FS-355614' do
          skip 'No user or workspace' if user.blank? || workspace_id.blank?
          doc = build_requested_document_for_storage(provider_name: provider_name, app_id: app_id)
          doc.update!(
            storage_status: Catalog::RequestedDocument.storage_statuses[:upload_success],
            meta: (doc.meta || {}).merge('storage_meta' => { 'actual_storage_path' => "/#{provider_name}/test.docx" })
          )

          body = list_documents_with_storage_meta(ids: doc.id, headers: auth_headers, include_storage_meta: true)

          expect(response).to have_http_status(:ok)
          expect(body['documents']).to be_an(Array)
          expect(body['documents'].first).to have_key('storage_meta')
          expect(body['documents'].first['storage_meta']['storage_app_name']).to eq(provider_name)
          expect(body['documents'].first['storage_meta'].keys).to eq(%w[storage_app_name storage_file_path storage_status storage_dynamic_folder_path])
        end
      end
    end
  end
end
