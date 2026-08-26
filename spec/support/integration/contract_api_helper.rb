# frozen_string_literal: true

require_relative 'base_api_helper'

# Contract API Helper
#
# Provides helper methods for contract private API operations used in request specs
# (type: :request). Endpoints from freshservice-private-apis/_build/freshservice-private.yaml.
#
# /api/_/contracts (private API):
#   GET    /api/_/contracts                  - list-contracts
#   POST   /api/_/contracts                  - create-contract
#   GET    /api/_/contracts/:id              - get-contract
#   PUT    /api/_/contracts/:id              - update-contract
#   PATCH  /api/_/contracts/:id              - update-contract-opreation (submit-for-approval | approve | reject)
#   GET    /api/_/contracts/:id/renewals     - get-contract-renewals
#   GET    /api/_/contracts/:id/associated-assets - get-contract-associated-assets
#   GET    /api/_/contracts/:id/attachments  - get-contracts-attachments
#   GET    /api/_/contracts/search           - search-contracts
#
# /api/channel/device42/* (Device42 channel API):
#   GET    /api/channel/device42/contract-types - channel-device42-list-contract-types
#   GET    /api/channel/device42/contract-types/:id/fields - channel-device42-list-contract-type-fields
#   GET    /api/channel/device42/contracts   - channel-device42-list-contracts
#   POST   /api/channel/device42/contracts   - channel-device42-create-contract
#   GET    /api/channel/device42/contracts/:id - channel-device42-get-contract
#   PUT    /api/channel/device42/contracts/:id - channel-device42-update-contract
#   PATCH  /api/channel/device42/contracts/:id - channel-device42-update-contract-opreation
#   GET    /api/channel/device42/contracts/:id/associated-assets - channel-device42-get-contract-associated-assets
#
# /api/_/central/sync/* (Central Sync, JWT auth):
#   POST   /api/_/central/sync/cmdb_contract - post-cmdb_contract-sync-request
#
# Contract schema (required for create/update): name, vendor_id, contract_number, contract_type_id
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication.
#
#   RSpec.describe 'Contract API', type: :request do
#     include Integration::ContractApiHelper
#
#     it 'lists contracts' do
#       response_data = list_contracts(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['contracts']).to be_an(Array)
#     end
#   end
#
module Integration
  module ContractApiHelper
    include Integration::BaseApiHelper

    CONTRACTS_PATH = '/api/_/contracts'
    DEVICE42_CONTRACT_TYPES_PATH = '/api/channel/device42/contract-types'
    DEVICE42_CONTRACTS_PATH = '/api/channel/device42/contracts'

    # ──────────────────────────────────────────────
    # CREATE
    # ──────────────────────────────────────────────

    # Create a new contract.
    # POST /api/_/contracts
    #
    # @param name [String] Name of the contract (required)
    # @param vendor_id [Integer] Vendor ID (required)
    # @param contract_number [String] Contract number, must be unique (required)
    # @param contract_type_id [Integer] Contract type ID (required)
    # @param description [String, nil] Description
    # @param start_date [String, nil] Start date (date-time)
    # @param end_date [String, nil] End date (date-time)
    # @param cost [Float, nil] Cost
    # @param auto_renew [Boolean, nil] Auto renew flag
    # @param notify_expiry [Boolean, nil] Notify expiry flag
    # @param notify_before [Integer, nil] Days before expiry to notify (1-365)
    # @param approver_id [Integer, nil] Approver agent ID
    # @param visible_to_id [Integer, nil] Agent group ID for visibility
    # @param notify_to [Array<String>, nil] Email addresses for expiry notifications
    # @param custom_fields [Hash, nil] Custom fields
    # @param software_id [Integer, nil] Software ID (software contracts only)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @param extra_params [Hash] Additional contract attributes
    # @return [Hash, nil] Parsed JSON response body { contract: {...} }
    def create_contract(name:, vendor_id:, contract_number:, contract_type_id:,
                        description: nil, start_date: nil, end_date: nil, cost: nil,
                        auto_renew: nil, notify_expiry: nil, notify_before: nil,
                        approver_id: nil, visible_to_id: nil, notify_to: nil,
                        custom_fields: nil, software_id: nil, headers: {}, **extra_params)
      params = compact_params(
        name: name,
        vendor_id: vendor_id,
        contract_number: contract_number,
        contract_type_id: contract_type_id,
        description: description,
        start_date: start_date,
        end_date: end_date,
        cost: cost,
        auto_renew: auto_renew,
        notify_expiry: notify_expiry,
        notify_before: notify_before,
        approver_id: approver_id,
        visible_to_id: visible_to_id,
        notify_to: notify_to,
        custom_fields: custom_fields,
        software_id: software_id
      ).merge(extra_params)

      body = { contract: params }
      json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
      post CONTRACTS_PATH, params: body.to_json, headers: json_headers
      parse_response_body
    end

    # Create a contract and return the created record, raising on failure.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @param name [String] Contract name
    # @param vendor_id [Integer] Vendor ID
    # @param contract_number [String] Contract number
    # @param contract_type_id [Integer] Contract type ID
    # @param extra_params [Hash] Additional contract attributes
    # @return [Hash] The created contract hash
    # @raise [RuntimeError] If creation fails
    def create_contract!(headers:, name:, vendor_id:, contract_number:, contract_type_id:, **extra_params)
      create_contract(
        name: name, vendor_id: vendor_id, contract_number: contract_number,
        contract_type_id: contract_type_id, headers: headers, **extra_params
      )
      parse_response_body!(expected_statuses: [201], resource_name: 'contract')&.dig('contract')
    end

    # ──────────────────────────────────────────────
    # LIST
    # ──────────────────────────────────────────────

    # List all contracts.
    # GET /api/_/contracts
    #
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body { contracts: [...] }
    def list_contracts(page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)

      get CONTRACTS_PATH, params: query_params, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # VIEW
    # ──────────────────────────────────────────────

    # Retrieve a single contract by ID.
    # GET /api/_/contracts/:id
    #
    # @param id [Integer] Contract ID
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body { contract: {...} }
    def get_contract(id:, headers: {})
      get "#{CONTRACTS_PATH}/#{id}", headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # UPDATE
    # ──────────────────────────────────────────────

    # Update an existing contract via PUT.
    # PUT /api/_/contracts/:id
    #
    # @param id [Integer] Contract ID to update
    # @param headers [Hash] HTTP headers (must include authentication)
    # @param attrs [Hash] Contract attributes (name, vendor_id, contract_number, contract_type_id required)
    # @return [Hash, nil] Parsed JSON response body { contract: {...} }
    def update_contract(id:, headers: {}, **attrs)
      body = { contract: attrs }
      json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
      put "#{CONTRACTS_PATH}/#{id}", params: body.to_json, headers: json_headers
      parse_response_body
    end

    # Submit for approval, approve, or reject a contract.
    # PATCH /api/_/contracts/:id?operation={submit-for-approval|approve|reject}
    # Returns 204 No Content on success.
    #
    # @param id [Integer] Contract ID
    # @param operation [String] One of: submit-for-approval, approve, reject
    # @param reason_to_reject [String, nil] Reason (required for reject, max 255 chars)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body (nil for 204)
    def patch_contract_status(id:, operation:, reason_to_reject: nil, headers: {})
      body = compact_params(reason_to_reject: reason_to_reject)
      json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
      path = "#{CONTRACTS_PATH}/#{id}?operation=#{CGI.escape(operation)}"

      patch path, params: body.to_json, headers: json_headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # RENEWALS
    # ──────────────────────────────────────────────

    # List all renewals for a contract.
    # GET /api/_/contracts/:id/renewals
    #
    # @param id [Integer] Contract ID
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body { renewal_details: [...] }
    def get_contract_renewals(id:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)

      get "#{CONTRACTS_PATH}/#{id}/renewals", params: query_params, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # ASSOCIATED ASSETS
    # ──────────────────────────────────────────────

    # List assets associated with a contract.
    # GET /api/_/contracts/:id/associated-assets
    #
    # @param id [Integer] Contract ID
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body { associated_assets: [...] }
    def get_contract_associated_assets(id:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)

      get "#{CONTRACTS_PATH}/#{id}/associated-assets", params: query_params, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # ATTACHMENTS
    # ──────────────────────────────────────────────

    # List attachments of a contract.
    # GET /api/_/contracts/:id/attachments
    #
    # @param id [Integer] Contract ID
    # @param page [Integer, nil] Page number
    # @param per_page [Integer, nil] Results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body { attachments: [...] }
    def get_contract_attachments(id:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)

      get "#{CONTRACTS_PATH}/#{id}/attachments", params: query_params, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # SEARCH
    # ──────────────────────────────────────────────

    # Search contracts.
    # GET /api/_/contracts/search
    #
    # @param q [String] Search term (required)
    # @param qf [String, nil] Query field to search
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body { contracts: [{ id, name }, ...] }
    def search_contracts(q:, qf: nil, headers: {})
      query_params = compact_params(q: q, qf: qf)

      get "#{CONTRACTS_PATH}/search", params: query_params, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # DEVICE42 CHANNEL API
    # ──────────────────────────────────────────────

    # List contract types (Device42 channel).
    # GET /api/channel/device42/contract-types
    def list_contract_types_device42(page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get DEVICE42_CONTRACT_TYPES_PATH, params: query_params, headers: headers
      parse_response_body
    end

    # List fields for a contract type (Device42 channel).
    # GET /api/channel/device42/contract-types/:id/fields
    def get_contract_type_fields_device42(id:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get "#{DEVICE42_CONTRACT_TYPES_PATH}/#{id}/fields", params: query_params, headers: headers
      parse_response_body
    end

    # List contracts (Device42 channel).
    # GET /api/channel/device42/contracts
    def list_contracts_device42(page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get DEVICE42_CONTRACTS_PATH, params: query_params, headers: headers
      parse_response_body
    end

    # Create contract (Device42 channel).
    # POST /api/channel/device42/contracts
    def create_contract_device42(name:, vendor_id:, contract_number:, contract_type_id:,
                                 headers: {}, **attrs)
      body = { contract: compact_params(name: name, vendor_id: vendor_id,
                                        contract_number: contract_number,
                                        contract_type_id: contract_type_id).merge(attrs) }
      json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
      post DEVICE42_CONTRACTS_PATH, params: body.to_json, headers: json_headers
      parse_response_body
    end

    # Get contract (Device42 channel).
    # GET /api/channel/device42/contracts/:id
    def get_contract_device42(id:, headers: {})
      get "#{DEVICE42_CONTRACTS_PATH}/#{id}", headers: headers
      parse_response_body
    end

    # Update contract (Device42 channel).
    # PUT /api/channel/device42/contracts/:id
    def update_contract_device42(id:, headers: {}, **attrs)
      body = { contract: attrs }
      json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
      put "#{DEVICE42_CONTRACTS_PATH}/#{id}", params: body.to_json, headers: json_headers
      parse_response_body
    end

    # Submit/Approve/Reject contract (Device42 channel).
    # PATCH /api/channel/device42/contracts/:id?operation=
    def patch_contract_status_device42(id:, operation:, reason_to_reject: nil, headers: {})
      body = compact_params(reason_to_reject: reason_to_reject)
      json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
      path = "#{DEVICE42_CONTRACTS_PATH}/#{id}?operation=#{CGI.escape(operation)}"
      patch path, params: body.to_json, headers: json_headers
      parse_response_body
    end

    # Get associated assets (Device42 channel).
    # GET /api/channel/device42/contracts/:id/associated-assets
    def get_contract_associated_assets_device42(id:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get "#{DEVICE42_CONTRACTS_PATH}/#{id}/associated-assets", params: query_params, headers: headers
      parse_response_body
    end

  end
end
