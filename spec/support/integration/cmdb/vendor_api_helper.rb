# frozen_string_literal: true

# Vendor API Helper
#
# Provides helper methods for CMDB vendor v2 API operations used in request specs.
# API Base Path: /api/v2/vendors
#
module Integration
  module Cmdb
    module VendorApiHelper
      include Integration::BaseApiHelper

      VENDORS_V2_PATH = '/api/v2/vendors'

      # ════════════════════════════════════════════════════════════════════
      # CREATE
      # ════════════════════════════════════════════════════════════════════

      # Create a new vendor via v2 API.
      #
      # POST /api/v2/vendors
      #
      # @param name [String] Vendor name (required)
      # @param description [String, nil] Description
      # @param contact_name [String, nil] Contact name
      # @param email [String, nil] Contact email
      # @param phone [String, nil] Phone number
      # @param address [Hash, nil] Address hash with keys: line1, city, state, country, zipcode
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional vendor attributes
      # @return [Hash, nil] Parsed JSON response body { vendor: {...} }
      def create_vendor(name:, description: nil, contact_name: nil, email: nil,
                        phone: nil, address: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          description: description,
          contact_name: contact_name,
          email: email,
          phone: phone,
          address: address
        ).merge(extra_params)

        body = { api_vendor: params }
        json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
        post VENDORS_V2_PATH, params: body.to_json, headers: json_headers
        parse_response_body
      end

      # Create a vendor and raise on failure.
      #
      # @return [Hash] The vendor hash from the parsed response
      # @raise [RuntimeError] If the response status is not 201
      def create_vendor!(headers:, name:, **extra_params)
        create_vendor(name: name, headers: headers, **extra_params)
        raise "Failed to process vendor: HTTP #{response.status} - #{response.body}" unless response.status == 201
      end

      # ════════════════════════════════════════════════════════════════════
      # SHOW
      # ════════════════════════════════════════════════════════════════════

      # Get a vendor by ID.
      #
      # GET /api/v2/vendors/:id
      #
      # @param id [Integer] Vendor ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body { vendor: {...} }
      def get_vendor(id:, headers: {})
        get "#{VENDORS_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════════
      # INDEX
      # ════════════════════════════════════════════════════════════════════

      # List all vendors.
      #
      # GET /api/v2/vendors
      #
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body { vendors: [...] }
      def list_vendors(per_page: nil, headers: {})
        query_params = compact_params(per_page: per_page)
        get VENDORS_V2_PATH, params: query_params, headers: headers.except('Content-Type', 'CONTENT_TYPE')
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════════
      # UPDATE
      # ════════════════════════════════════════════════════════════════════

      # Update a vendor.
      #
      # PUT /api/v2/vendors/:id
      #
      # @param id [Integer] Vendor ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Vendor attributes to update
      # @return [Hash, nil] Parsed JSON response body { vendor: {...} }
      def update_vendor(id:, headers: {}, **attrs)
        body = { api_vendor: attrs }
        json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
        put "#{VENDORS_V2_PATH}/#{id}", params: body.to_json, headers: json_headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════════
      # DELETE
      # ════════════════════════════════════════════════════════════════════

      # Delete a vendor.
      #
      # DELETE /api/v2/vendors/:id
      #
      # @param id [Integer] Vendor ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def delete_vendor(id:, headers: {})
        delete "#{VENDORS_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end
    end
  end
end
