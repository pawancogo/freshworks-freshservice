# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Integration tests for Document Storage configuration (admin flow).
# Covers backend behaviour mapped from:
#   - GDrive Test cases - Admin flow for Google drive.csv (FS-355614); see Gdrive Test cases/Admin Flow for Google drive/BACKEND_COVERAGE_MAPPING.md
#   - Sharepoint test cases (new_run_2026_03_16-1773659444.csv); see Sharepoint test cases/BACKEND_COVERAGE_MAPPING.md
# Same validation applies to any storage provider (SharePoint, Google Drive, Box) via DocumentStorageProviderRegistry.
#
RSpec.describe 'Document Storage Configuration API', type: :request do
  include DocumentGeneratorHelper
  include Integration::DocumentStorage::StorageAppsApiHelper
  include Integration::DocumentStorage::DocumentTemplateStorageApiHelper
  include Integration::DocumentStorage::StorageAppPlaceholderApiHelper
  include Integration::DocumentStorage::MarketplaceStubHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:auth_headers) { headers }
  let(:workspace_id) { Account.current.workspaces.visible.first&.display_id || Workspace.primary_workspace&.display_id }
  let(:storage_provider_for_stub) { DocumentStorageProviderRegistry.all.find { |p| DocumentStorageProviderRegistry.app_id_for(p).present? } }
  let(:storage_app_id) { DocumentStorageProviderRegistry.app_id_for(storage_provider_for_stub) }

  before do
    make_account_current
    @account = Account.current
    headers['HTTP_COOKIE'] = generate_cookie(user)
    ensure_storage_provider_extension_ids
    if storage_provider_for_stub.present?
      stub_storage_apps_for_provider(storage_provider_for_stub)
    else
      stub_storage_apps_empty
    end
  end

  describe 'GET /api/_/storage_apps' do
    include_examples 'document storage app index'

    context 'when no storage app is installed (empty list stubbed)', testID: %w[TC-61788216 TC-61821463] do
      before { stub_storage_apps_empty }

      it 'returns 200 and empty storage_apps list' do
        list_storage_apps(headers: auth_headers)
        expect(response).to have_http_status(:ok)
        body = parse_response_body
        expect(body['storage_apps']).to eq([])
      end
    end

    include_examples 'storage apps list includes only installed when stubbed'
  end

  describe 'GET document_templates/storage-app-placeholder' do
    it 'returns 200 and JSON placeholder modules for storage path input', testID: %w[TC-61788227 TC-61821488] do
      skip 'No workspace_id' if workspace_id.blank?
      get_storage_app_placeholders(workspace_id: workspace_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')

      body = parse_response_body
      expect(body).to be_an(Array)
      expect(body).not_to be_empty

      module_names = body.map { |m| m['name'] }
      expect(module_names).to include('requester', 'requested_for')

      leaf_placeholders = []
      body.each do |mod|
        expect(mod).to include('name', 'type', 'placeholders')
        expect(mod['type']).to eq('module')
        expect(mod['placeholders']).to be_an(Array)

        mod['placeholders'].each do |group|
          expect(group['type']).to eq('group')
          expect(group['placeholders']).to be_an(Array)

          group['placeholders'].each do |node|
            stack = [node]
            until stack.empty?
              n = stack.pop
              nested = n['placeholders']
              if nested.is_a?(Array) && nested.any?
                stack.concat(nested)
              else
                leaf_placeholders << n
              end
            end
          end
        end
      end

      expect(leaf_placeholders).not_to be_empty
      leaf_placeholders.each do |ph|
        expect(ph).to include('name', 'label', 'value', 'dom_type')
        expect(ph['value']).to be_a(String)
        expect(ph['value']).to start_with('{{').and end_with('}}')
        expect(ph['dom_type']).to eq('text')
      end
    end
  end

  describe 'PATCH document template storage configuration' do
    let(:template_id) { @created_template_id }

    before do
      next if workspace_id.blank?
      template = build_doc_template(workspace_id: workspace_id, attachment: true)
      @created_template_id = template&.id
    end

    context 'when template was created and storage_app_id is available' do
      before do
        skip 'No workspace_id' if workspace_id.blank?
        skip 'No template (build_doc_template failed)' if template_id.blank?
        skip 'No storage provider with app_id in config' if storage_app_id.blank?
      end

      include_examples 'document template storage path validation'
    end
  end
end
