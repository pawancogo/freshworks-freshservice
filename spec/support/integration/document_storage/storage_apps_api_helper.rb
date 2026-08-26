# frozen_string_literal: true

# Multiple Integration::DocumentStorage::* helpers are grouped in this support file for request specs (filename is historical).
# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
require_relative '../base_api_helper'

# Document Storage Apps API Helper
#
# Provides helper methods for Document Storage configuration API operations used in
# request specs (type: :request). Supports any storage provider (SharePoint, Box, etc.)
# configured via MarketplaceConfig::MKP_EXTENSION_IDS.
#
# Private API (cookie/auth):
#   GET  /api/_/storage_apps           - List installed storage apps (for admin UI)
#
# Public API (query param storage_provider):
#   GET    /api/v2/storage_apps/stats?storage_provider=<name>   - Template count for provider
#   DELETE /api/v2/storage_apps?storage_provider=<name>        - Disconnect provider (enqueues job)
#
# Usage:
#   include Integration::DocumentStorage::StorageAppsApiHelper
#   list_storage_apps(headers: auth_headers)
#   storage_app_stats(storage_provider: provider_name, headers: auth_headers)
#
module Integration
  module DocumentStorage
    module StorageAppsApiHelper
      include Integration::BaseApiHelper

      STORAGE_APPS_PRIVATE_PATH = '/api/_/storage_apps'
      STORAGE_APPS_PUBLIC_PATH  = '/api/v2/storage_apps'

      # GET /api/_/storage_apps - list storage apps available/installed for the account
      #
      # @param headers [Hash] Request headers (must include auth)
      # @return [Hash] Parsed JSON response (e.g. { 'storage_apps' => [...] })
      def list_storage_apps(headers: {})
        get STORAGE_APPS_PRIVATE_PATH, headers: headers
        parse_response_body
      end

      # GET /api/v2/storage_apps/stats?storage_provider=<name>
      #
      # @param storage_provider [String] Provider key from DocumentStorageProviderRegistry (e.g. sharepoint_document, box_document)
      # @param headers [Hash] Request headers
      # @return [Hash] Parsed JSON (e.g. { 'stats' => { 'template_count' => 0 } })
      def storage_app_stats(storage_provider:, headers: {})
        get "#{STORAGE_APPS_PUBLIC_PATH}/stats", params: { storage_provider: storage_provider }, headers: headers
        parse_response_body
      end

      # DELETE /api/v2/storage_apps?storage_provider=<name>
      # Query string is required so params reach the controller (DELETE params are not always merged in integration tests).
      #
      # @param storage_provider [String] Provider key
      # @param headers [Hash] Request headers
      # @return [Integer] response.status
      def disconnect_storage_app(storage_provider:, headers: {})
        path = "#{STORAGE_APPS_PUBLIC_PATH}?storage_provider=#{ERB::Util.url_encode(storage_provider)}"
        delete path, headers: headers
        response.status
      end
    end
  end
end

# Requested Document storage-related API (public v2)
# Paths: GET /api/v2/documents, PATCH /api/v2/requested_documents/:id/storage_status
module Integration
  module DocumentStorage
    module RequestedDocumentStorageApiHelper
      include Integration::BaseApiHelper

      DOCUMENTS_INDEX_PATH = '/api/v2/documents'
      REQUESTED_DOCUMENT_STORAGE_STATUS_PATH = '/api/v2/requested_documents'

      # GET /api/v2/documents?ids=1,2&include=storage_meta
      def list_documents_with_storage_meta(ids:, headers: {}, include_storage_meta: true)
        params = { ids: Array(ids).join(',') }
        params[:include] = 'storage_meta' if include_storage_meta
        get DOCUMENTS_INDEX_PATH, params: params, headers: headers
        parse_response_body
      end

      # PATCH /api/v2/requested_documents/:id/storage_status
      # Body: { requested_document: { storage_status: 'upload_success'|'upload_failed', actual_storage_path?: string, error_code?: string } }
      def update_requested_document_storage_status(document_id:, storage_status:, actual_storage_path: nil, error_code: nil, headers: {})
        body = { requested_document: { storage_status: storage_status } }
        body[:requested_document][:actual_storage_path] = actual_storage_path if actual_storage_path.present?
        body[:requested_document][:error_code] = error_code if error_code.present?
        patch "#{REQUESTED_DOCUMENT_STORAGE_STATUS_PATH}/#{document_id}/storage_status",
              params: body.to_json,
              headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end
    end
  end
end

# Document template storage configuration helpers for integration specs.
# Use DocumentGeneratorHelper#build_doc_template(workspace_id:, attachment: true) to create templates.
# Storage updates use PATCH to the admin document_templates endpoint; get_document_template reads via the model.
module Integration
  module DocumentStorage
    DocumentTemplateStorageResult = Struct.new(:status, :body, keyword_init: true)

    module DocumentTemplateStorageApiHelper
      include Integration::BaseApiHelper

      # PATCH /api/_/ws/:workspace_id/admin/document_templates/:id — updates storage_app_id and storage_config
      # (routing, middleware, TemplateValidation, and blueprint rendering). Same contract as the admin UI.
      #
      # Returns DocumentTemplateStorageResult where +status+ is the Rack symbol for the HTTP status
      # (+:ok+, +:bad_request+, +:internal_server_error+, etc.) and +body+ is the parsed JSON (empty hash if the
      # body is not JSON).
      def update_document_template_storage(workspace_id:, template_id:, storage_app_id:, storage_path:, headers: {})
        ensure_account_current_for_document_template_storage!(workspace_id)
        path = "/api/_/ws/#{workspace_id}/admin/document_templates/#{template_id}"
        patch path,
              params: {
                template: {
                  storage_app_id: storage_app_id,
                  storage_config: { storage_path: storage_path.to_s }
                }
              },
              headers: headers,
              as: :json

        body =
          begin
            parsed = parse_response_body
            parsed.is_a?(Hash) ? parsed : {}
          rescue JSON::ParserError
            {}
          end
        DocumentTemplateStorageResult.new(
          status: document_template_storage_http_status_symbol,
          body: body
        )
      end

      # Load template via the model (no HTTP). Returns hash in API-like shape for shared examples.
      def get_document_template(workspace_id:, template_id:, headers: {})
        ensure_account_current_for_document_template_storage!(workspace_id)
        template = DocumentTemplate.find_by!(id: template_id, account_id: Account.current.id)
        { 'document_template' => { 'id' => template.id, 'storage_app_id' => template.storage_app_id, 'storage_config' => template.storage_config } }
      end

      private

      def document_template_storage_http_status_symbol
        return :ok if response.status == 200

        Rack::Utils::SYMBOL_TO_STATUS_CODE.invert[response.status] || response.status
      end

      # Establishes thread-local account (tenant) before DocumentTemplate queries. Callers may lose
      # Account.current after Sidekiq::Testing.inline!; @account from the example is used when present.
      def ensure_account_current_for_document_template_storage!(workspace_id)
        raise ArgumentError, 'workspace_id is required' if workspace_id.blank?

        if instance_variable_defined?(:@account) && @account.present?
          @account.make_current
          Workspace.unscoped.find_by!(display_id: workspace_id, account_id: Account.current.id)
        elsif Account.current.present?
          Account.current.make_current
          Workspace.unscoped.find_by!(display_id: workspace_id, account_id: Account.current.id)
        else
          workspace = Workspace.unscoped.find_by!(display_id: workspace_id)
          workspace.account.make_current
        end
      end
    end

    # GET storage-app-placeholder (CSV #17: typing '{{' shows allowed placeholders)
    # Returns placeholders for storage path input.
    module StorageAppPlaceholderApiHelper
      include Integration::BaseApiHelper

      def storage_app_placeholders_path(workspace_id)
        "/api/_/ws/#{workspace_id}/admin/document_templates/storage-app-placeholder"
      end

      def get_storage_app_placeholders(workspace_id:, headers: {})
        get storage_app_placeholders_path(workspace_id), headers: headers
        parse_response_body
      end
    end
  end
end
# rubocop:enable Zeitwerk/Naming
