# frozen_string_literal: true

require_relative '../base_api_helper'

# Attachments API Helper
#
# Provides helper methods for attachment API operations used in request specs
# (type: :request). Combines both the public v2 API and the private API.
#
# Public API Base Path:  /api/v2/attachments, /api/v2/itil_attachments
# Private API Base Path: /api/_/attachments, /api/_/itil_attachments, /api/_/shared_attachments
#
# Endpoint categories covered (from freshservice.yml / freshservice-private.yml):
#
#   ── Public API (v2) ──
#   Download            - download attachment, download ITIL attachment (GET, returns 302 redirect)
#   Conversation        - delete attachment from conversation
#   Contracts           - list attachments of a contract
#
#   ── Private API (_) ──
#   Attachments         - create, delete (helpdesk attachments)
#   ITIL Attachments    - create, delete (ITIL module attachments)
#   Shared Attachments  - create, delete (shared/uploaded attachments)
#
# AttachmentRequest body (for create): content (base64), content_content_type,
# content_file_name, content_file_size, content_updated_at
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Attachments API', type: :request do
#     include Integration::Core::AttachmentsApiHelper
#
#     let(:user) { create(:user, :agent) }
#     let(:headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'creates and deletes an attachment' do
#       create_attachment(body: { content: 'data:image/png;base64,...', ... }, headers: headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module AttachmentsApiHelper
      include Integration::BaseApiHelper

      ATTACHMENTS_V2_PATH       = '/api/v2/attachments'
      ITIL_ATTACHMENTS_V2_PATH  = '/api/v2/itil_attachments'
      ATTACHMENTS_PATH          = '/api/_/attachments'
      ITIL_ATTACHMENTS_PATH     = '/api/_/itil_attachments'
      SHARED_ATTACHMENTS_PATH   = '/api/_/shared_attachments'
      CONVERSATIONS_V2_PATH     = '/api/v2/conversations'
      CONTRACTS_V2_PATH         = '/api/v2/contracts'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — DOWNLOAD
      # ════════════════════════════════════════════════════════════════

      # Download an attachment. Returns 302 redirect to the attachment URL.
      #
      # @param attachment_id [Integer] Unique ID of the attachment
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response is a 302 redirect; use response.status, response.headers['Location']
      def download_attachment(attachment_id:, headers: {})
        get "#{ATTACHMENTS_V2_PATH}/#{attachment_id}", headers: headers
        nil
      end

      # Download an ITIL attachment. Returns 302 redirect to the attachment URL.
      #
      # @param attachment_id [Integer] Unique ID of the ITIL attachment
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response is a 302 redirect; use response.status, response.headers['Location']
      def download_itil_attachment(attachment_id:, headers: {})
        get "#{ITIL_ATTACHMENTS_V2_PATH}/#{attachment_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONVERSATION ATTACHMENTS
      # ════════════════════════════════════════════════════════════════

      # Delete an attachment from a conversation (reply or note).
      #
      # @param conversation_id [Integer] ID of the reply or note
      # @param attachment_id [Integer] ID of the attachment to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_conversation_attachment(conversation_id:, attachment_id:, headers: {})
        delete "#{CONVERSATIONS_V2_PATH}/#{conversation_id}/attachments/#{attachment_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CONTRACT ATTACHMENTS
      # ════════════════════════════════════════════════════════════════

      # List all attachments of a contract.
      #
      # @param contract_id [Integer] ID of the contract
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with attachments array
      def list_contract_attachments(contract_id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get "#{CONTRACTS_V2_PATH}/#{contract_id}/attachments", params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ATTACHMENTS (Helpdesk)
      # ════════════════════════════════════════════════════════════════

      # Create a helpdesk attachment from UI.
      # Body must include: content (base64), content_content_type, content_file_name, content_updated_at.
      #
      # @param body [Hash] AttachmentRequest (content, content_content_type, content_file_name,
      #   content_file_size, content_updated_at)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with attachment data
      def create_attachment(body:, headers: {})
        post ATTACHMENTS_PATH, params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a helpdesk attachment.
      #
      # @param attachment_id [Integer] ID of the attachment
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_attachment(attachment_id:, headers: {})
        delete "#{ATTACHMENTS_PATH}/#{attachment_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ITIL ATTACHMENTS
      # ════════════════════════════════════════════════════════════════

      # Create an ITIL attachment from UI.
      # Body must include: content (base64), content_content_type, content_file_name, content_updated_at.
      #
      # @param body [Hash] AttachmentRequest (content, content_content_type, content_file_name,
      #   content_file_size, content_updated_at)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with attachment data
      def create_itil_attachment(body:, headers: {})
        post ITIL_ATTACHMENTS_PATH, params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete an ITIL attachment.
      #
      # @param attachment_id [Integer] ID of the ITIL attachment
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_itil_attachment(attachment_id:, headers: {})
        delete "#{ITIL_ATTACHMENTS_PATH}/#{attachment_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SHARED ATTACHMENTS
      # ════════════════════════════════════════════════════════════════

      # Create a shared attachment from UI.
      # Body must include: content (base64), content_content_type, content_file_name, content_updated_at.
      #
      # @param body [Hash] AttachmentRequest (content, content_content_type, content_file_name,
      #   content_file_size, content_updated_at)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with attachment data
      def create_shared_attachment(body:, headers: {})
        post SHARED_ATTACHMENTS_PATH, params: body.to_json, headers: headers
        parse_response_body
      end

      # Delete a shared attachment.
      #
      # @param attachment_id [Integer] ID of the shared attachment
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_shared_attachment(attachment_id:, headers: {})
        delete "#{SHARED_ATTACHMENTS_PATH}/#{attachment_id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  CONVENIENCE / FACTORY METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default attachment request body for create.
      # Override any key by passing keyword arguments.
      #
      # @param content [String] Base64-encoded file content (e.g. 'data:application/pdf;base64,...')
      # @param content_type [String] MIME type (e.g. 'application/pdf')
      # @param file_name [String] Original file name
      # @param overrides [Hash] Attribute overrides (content_file_size, content_updated_at)
      # @return [Hash] Attachment request body
      def default_attachment_body(content:, content_type:, file_name:, **overrides)
        {
          content: content,
          content_content_type: content_type,
          content_file_name: file_name,
          content_file_size: (content.bytesize rescue content.length),
          content_updated_at: Time.current.to_f
        }.merge(overrides)
      end
    end
  end
end
