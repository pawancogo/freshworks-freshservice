# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Integration tests for Document Storage app uninstall (disconnect) flow.
# Maps to: GDrive Test cases - Admin and agent impacts with App uninstall.csv (FS-345651).
#
# Backend behaviour: DELETE /api/v2/storage_apps enqueues StorageDataDestroyer; when the job
# runs it clears storage_app_id and storage_config on templates and clears storage data on
# requested documents for that provider. Same for any provider in DocumentStorageProviderRegistry.
#
RSpec.describe 'Document Storage App Uninstall (disconnect)', type: :request do
  include DocumentGeneratorHelper
  include Integration::DocumentStorage::StorageAppsApiHelper
  include Integration::DocumentStorage::DocumentTemplateStorageApiHelper
  include Integration::DocumentStorage::MarketplaceStubHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:auth_headers) { headers }
  let(:workspace_id) { Account.current.workspaces.visible.first&.display_id || Workspace.primary_workspace&.display_id }

  before do
    make_account_current
    @account = Account.current
    headers['HTTP_COOKIE'] = generate_cookie(user)
    headers['Authorization'] = generate_authorization_header(user) if user
    ensure_storage_provider_extension_ids
    provider = Integration::DocumentStorage::StorageProviderRegistry.all.find { |p| storage_app_id_for_provider(p).present? }
    stub_storage_apps_for_provider(provider) if provider.present?
  end

  # ---- CSV: Verify linked document templates revert to no storage app on uninstall ----
  describe 'DELETE /api/v2/storage_apps (disconnect) clears linked templates', testID: %w[TC-61788456 TC-61821481] do
    DocumentStorageProviderRegistry.all.each do |provider_name|
      app_id = DocumentStorageProviderRegistry.app_id_for(provider_name)
      next if app_id.blank?

      context "when storage_provider is #{provider_name}" do
        before do
          stub_storage_apps_for_provider(provider_name)
        end

        it 'returns 202 and clears storage_app_id and storage_config from linked templates' do
          skip 'No workspace_id' if workspace_id.blank?
          template = build_doc_template(workspace_id: workspace_id, attachment: true)
          template_id = template&.id
          skip 'No template (build_doc_template failed)' if template_id.blank?

          result = update_document_template_storage(
            workspace_id: workspace_id,
            template_id: template_id,
            storage_app_id: app_id,
            storage_path: 'UninstallTest/Path',
            headers: auth_headers
          )
          expect(result.status).to eq(:ok)

          Sidekiq::Testing.inline! do
            status = disconnect_storage_app(storage_provider: provider_name, headers: auth_headers)
            expect(status).to eq(202)
          end

          body = get_document_template(workspace_id: workspace_id, template_id: template_id, headers: auth_headers)
          expect(body['document_template']['storage_app_id']).to be_nil
          expect(body['document_template']['storage_config']).to be_blank
        end
      end
    end
  end

  # ---- CSV: Verify system handles uninstall when no templates are linked ----
  describe 'DELETE /api/v2/storage_apps when no templates linked', testID: 'TC-61788456' do
    it 'returns 202 Accepted' do
      provider = Integration::DocumentStorage::StorageProviderRegistry.all.find { |p| storage_app_id_for_provider(p).present? }
      skip 'No storage provider with app_id in config' if provider.blank?
      ensure_storage_provider_extension_ids
      stub_storage_apps_for_provider(provider)
      status = disconnect_storage_app(storage_provider: provider, headers: auth_headers)
      expect(status).to eq(202)
    end
  end
end
