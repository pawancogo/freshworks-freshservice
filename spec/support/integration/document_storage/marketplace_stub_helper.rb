# frozen_string_literal: true

# Helper to stub marketplace storage apps in integration tests.
# Stubs the HTTP layer used by Marketplace::ApiActions#fetch_installed_apps and
# #fetch_storage_apps (FreshRequest::Client GETs), not the controller.
#
# Usage:
#   stub_storage_apps_for_provider(provider_name)
#   stub_storage_apps_for_provider(provider_name, display_name: 'My Integration', app_enabled: false)
#
# Provider names come from DocumentStorageProviderRegistry; each must exist in config (marketplace.yml mkp_extension_ids).
#
module Integration
  module DocumentStorage
    module MarketplaceStubHelper
      DEFAULT_STUB_INSTALLED_APP_ID = 1_014_423

      def stub_storage_apps_for_provider(provider_name, display_name: nil, app_enabled: true)
        app_id = storage_app_id_for_provider(provider_name)
        return [] if app_id.blank?

        # Ensure controller lookup finds this provider (constant may be empty or not yet stubbed in this example)
        current = MarketplaceConfig::MKP_EXTENSION_IDS || {}
        ids = {}
        current.each { |k, v| ids[k.to_s] = v; ids[k.to_sym] = v }
        ids[provider_name.to_s] = app_id
        ids[provider_name.to_sym] = app_id
        stub_const('MarketplaceConfig::MKP_EXTENSION_IDS', ids)

        display_name ||= provider_name.to_s.titleize.gsub(' Document', '')

        clear_storage_apps_marketplace_cache!
        stub_marketplace_storage_apps_http!(
          installations_body: marketplace_installations_stub_body(app_id, app_enabled: app_enabled),
          storage_apps_body: marketplace_document_storage_stub_body(app_id, display_name)
        )

        [
          {
            id: app_id,
            name: display_name,
            storage_provider_name: provider_name.to_s,
            installed_app_id: DEFAULT_STUB_INSTALLED_APP_ID,
            app_enabled: app_enabled
          }
        ]
      end

      def stub_storage_apps_empty
        clear_storage_apps_marketplace_cache!
        stub_marketplace_storage_apps_http!(
          installations_body: { 'installations' => [] },
          storage_apps_body: { 'apps' => [] }
        )
      end

      def stub_storage_apps_api_error
        clear_storage_apps_marketplace_cache!
        # 500 on installations causes get_storage_apps_details to raise; get_storage_apps rescues and returns FAILED_ERR.
        stub_request(:get, marketplace_installations_url_matcher)
          .to_return(
            status: 500,
            body: { 'error' => 'stub marketplace failure' }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      # Stub MKP_EXTENSION_IDS so controller lookup works (params may be string or symbol; config may use either).
      # Uses existing constant when present; when nil/empty (e.g. in some test loads), reads from marketplace.yml so no hardcoded ids.
      def ensure_storage_provider_extension_ids
        current = MarketplaceConfig::MKP_EXTENSION_IDS
        if current.blank?
          config = YAML.load_file(Rails.root.join('config/marketplace.yml').to_s)[Rails.env]
          raw = config&.symbolize_keys&.dig(:mkp_extension_ids) || config&.dig('mkp_extension_ids') || {}
          current = raw.is_a?(Hash) ? raw : {}
        end
        # Support both string and symbol key lookup (params[:storage_provider] can vary by Rails version/request)
        ids = {}
        current.each { |k, v| ids[k.to_s] = v; ids[k.to_sym] = v }
        stub_const('MarketplaceConfig::MKP_EXTENSION_IDS', ids)
      end

      # Resolve app_id from MKP_EXTENSION_IDS (tries string and symbol key). No default; config must have the provider.
      def storage_app_id_for_provider(provider_name)
        ids = MarketplaceConfig::MKP_EXTENSION_IDS
        return nil unless ids
        id = ids[provider_name] || ids[provider_name.to_sym]
        id.presence
      end

      private

      def clear_storage_apps_marketplace_cache!
        account = Account.current
        return if account.blank?

        MemcacheKeys.delete_from_cache(MemcacheKeys.key(:storage_apps, account.id))
      end

      # Matches GET to pod installations endpoint (FreshRequest may append ?app_type=marketplace).
      def marketplace_installations_url_matcher
        base = Va::OrchestrationConstants::MKP_API_INSTALLATIONS
        /\A#{Regexp.escape(base)}(\?|$)/
      end

      def document_storage_collection_url
        account = Account.current
        raise 'Account.current required for marketplace storage stubs' if account.blank?

        "#{MarketplaceConfig::MKP_API_V1_URL}/collections/document_storage?account=#{account.id}&include=installed"
      end

      def stub_marketplace_storage_apps_http!(installations_body:, storage_apps_body:)
        stub_request(:get, marketplace_installations_url_matcher)
          .to_return(
            status: 200,
            body: installations_body.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
        stub_request(:get, document_storage_collection_url)
          .to_return(
            status: 200,
            body: storage_apps_body.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      def marketplace_installations_stub_body(app_id, app_enabled:)
        {
          'installations' => [
            {
              'id' => DEFAULT_STUB_INSTALLED_APP_ID.to_s,
              'app_id' => app_id.to_s,
              'version_id' => '1',
              'enabled' => app_enabled,
              'settings' => {}
            }
          ]
        }
      end

      def marketplace_document_storage_stub_body(app_id, display_name)
        {
          'apps' => [
            {
              'id' => app_id,
              'name' => display_name,
              'locale' => {
                'texts' => {
                  'display_name' => display_name,
                  'overview' => 'Integration stub'
                }
              },
              'cover_arts' => []
            }
          ]
        }
      end
    end
  end
end
