# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for Document Storage app disable flow.
# Maps to: GDrive Test cases - App disable flow.csv (FS-345650).
#
# Backend behaviour: GET /api/_/storage_apps returns apps with app_enabled from the marketplace.
# When app_enabled is false, the UI shows the app as disabled and can show warnings on templates.
# There is no separate "disable" API; disable state comes from marketplace installation.
#
RSpec.describe 'Document Storage App Disable Flow', type: :request do
  include Integration::DocumentStorage::StorageAppsApiHelper
  include Integration::DocumentStorage::MarketplaceStubHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:auth_headers) { headers }

  before do
    make_account_current
    headers['HTTP_COOKIE'] = generate_cookie(user)
    ensure_storage_provider_extension_ids
  end

  let(:example_provider) { Integration::DocumentStorage::StorageProviderRegistry.all.find { |p| storage_app_id_for_provider(p).present? } }

  # ---- CSV: Verify list returns app with enabled state for UI (dropdown, warnings) ----
  describe 'GET /api/_/storage_apps', testID: %w[TC-61788616 TC-61821502 TC-61821525 TC-61821526] do
    it 'returns storage_apps with app_enabled when app is enabled' do
      skip 'No storage provider with app_id in config' if example_provider.blank?
      stub_storage_apps_for_provider(example_provider, app_enabled: true)
      list_storage_apps(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      body = parse_response_body
      expect(body['storage_apps']).to be_a(Array)
      app = body['storage_apps'].first
      expect(app).to have_key('app_enabled')
      expect(app['app_enabled']).to eq(true)
    end

    it 'returns storage_apps with app_enabled false when app is disabled' do
      skip 'No storage provider with app_id in config' if example_provider.blank?
      stub_storage_apps_for_provider(example_provider, app_enabled: false)
      list_storage_apps(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      body = parse_response_body
      expect(body['storage_apps']).to be_a(Array)
      app = body['storage_apps'].first
      expect(app).to have_key('app_enabled')
      expect(app['app_enabled']).to eq(false)
    end
  end
end
