# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for Document Storage configuration API.
#
# Validates storage apps endpoints for any supported provider (SharePoint today;
# Box and others when added). Uses a shared-example framework so adding a new
# storage app only requires registering it in StorageProviderRegistry and
# optionally adding provider-specific examples.
#
# Endpoints under test:
#   GET    /api/_/storage_apps              - List storage apps (private)
#   GET    /api/v2/storage_apps/stats        - Stats for a provider (public)
#   DELETE /api/v2/storage_apps              - Disconnect provider (public)
#
RSpec.describe 'Document Storage Apps API', type: :request do
  include Integration::DocumentStorage::StorageAppsApiHelper
  include Integration::DocumentStorage::MarketplaceStubHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:auth_headers) { headers }

  before do
    headers['HTTP_COOKIE'] = generate_cookie(user)
    headers['Authorization'] = generate_authorization_header(user) if user
    ensure_storage_provider_extension_ids
    provider = Integration::DocumentStorage::StorageProviderRegistry.all.find { |p| storage_app_id_for_provider(p).present? }
    stub_storage_apps_for_provider(provider) if provider.present?
  end

  describe 'GET /api/_/storage_apps (index)' do
    include_examples 'document storage app index'
  end

  describe 'storage provider stats and destroy' do
    # Run the same contract for every registered document storage provider that has an app_id in config
    Integration::DocumentStorage::StorageProviderRegistry.all.each do |provider_name|
      context "when storage_provider is #{provider_name}" do
        before do
          skip 'Provider not in config (marketplace.yml mkp_extension_ids)' if storage_app_id_for_provider(provider_name).blank?
          stub_storage_apps_for_provider(provider_name)
        end

        include_examples 'document storage app stats and destroy', storage_provider: provider_name
      end
    end
  end

  describe 'GET /api/_/storage_apps error path' do
    it 'returns 500 when marketplace returns error', testID: '-' do
      stub_storage_apps_api_error
      list_storage_apps(headers: auth_headers)
      expect(response).to have_http_status(:internal_server_error)
    end
  end

  # CSV FS-355614: list/dropdown behaviour (backend returns storage_apps; only installed have installed_app_id)
  describe 'GET /api/_/storage_apps list structure' do
    it 'returns storage_apps with id and name for each app', testID: 'FS-355614' do
      list_storage_apps(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      body = parse_response_body
      body['storage_apps'].each do |app|
        expect(app).to have_key('id')
        expect(app).to have_key('name')
      end
    end
  end
end
