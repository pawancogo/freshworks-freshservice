# frozen_string_literal: true

# Product API Helper
#
# Provides helper methods for CMDB product private API operations used in request specs.
# API Base Path: /api/_/products
#
module Integration
  module Cmdb
    module ProductApiHelper
      include Integration::BaseApiHelper

      PRODUCTS_PATH = '/api/_/products'

      # Create a new product.
      # POST /api/_/products
      #
      # @param name [String] Product name (required)
      # @param asset_type_id [Integer] CI type / asset type ID (required)
      # @param manufacturer [String, nil] Manufacturer
      # @param status [Integer, nil] Status (1=production, 2=pipeline, 3=retired)
      # @param mode_of_procurement [Integer, nil] Acq mode (1=buy, 2=lease, 3=both)
      # @param depreciation_type_id [Integer, nil] Depreciation ID
      # @param description [String, nil] Description
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional product attributes
      # @return [Hash, nil] Parsed JSON response body { product: {...} }
      def create_product(name:, asset_type_id:, manufacturer: nil, status: nil,
                         mode_of_procurement: nil, depreciation_type_id: nil,
                         description: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          asset_type_id: asset_type_id,
          manufacturer: manufacturer,
          status: status,
          mode_of_procurement: mode_of_procurement,
          depreciation_type_id: depreciation_type_id,
          description: description
        ).merge(extra_params)

        body = { api_product: params }
        json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
        post PRODUCTS_PATH, params: body.to_json, headers: json_headers
        parse_response_body
      end

      # Create a product and return the created record, raising on failure.
      def create_product!(headers:, name:, asset_type_id:, **extra_params)
        create_product(name: name, asset_type_id: asset_type_id, headers: headers, **extra_params)
        parse_response_body!(expected_statuses: [201], resource_name: 'product')&.dig('product')
      end

      # List all products.
      # GET /api/_/products
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_products(headers: {})
        get PRODUCTS_PATH, headers: headers
        parse_response_body
      end

      # Get product by ID (show with optional include=vendors).
      # GET /api/_/products/:id
      #
      # @param id [Integer] Product ID
      # @param include [String, nil] Optional include parameter (e.g. 'vendors')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_product(id:, include: nil, headers: {})
        query_params = compact_params(include: include)
        get "#{PRODUCTS_PATH}/#{id}", params: query_params, headers: headers
        parse_response_body
      end

      # Update a product.
      # PUT /api/_/products/:id
      #
      # @param id [Integer] Product ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Product attributes to update
      # @return [Hash, nil] Parsed JSON response body
      def update_product(id:, headers: {}, **attrs)
        body = { api_product: attrs }
        json_headers = { 'Content-Type' => 'application/json' }.merge(headers)
        put "#{PRODUCTS_PATH}/#{id}", params: body.to_json, headers: json_headers
        parse_response_body
      end

      # Delete a product.
      # DELETE /api/_/products/:id
      #
      # @param id [Integer] Product ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def delete_product(id:, headers: {})
        delete "#{PRODUCTS_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # Add vendor to product via itil products API.
      # POST /itil/products/:id/add_vendor
      #
      # @param product_id [Integer] Product ID
      # @param vendor_id [Integer] Vendor ID
      # @param price [Numeric, nil] Price (default 0)
      # @param quantity [Integer, nil] Quantity (default 1)
      # @param warranty_years [Integer, nil] Warranty years
      # @param warranty_months [Integer, nil] Warranty months
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Boolean] true if association was created (response success)
      def add_vendor_to_product(product_id:, vendor_id:, price: 100, quantity: 1,
                                warranty_years: nil, warranty_months: nil, headers: {})
        params = {
          itil_product_vendor: compact_params(
            vendor_id: vendor_id,
            price: price,
            quantity: quantity,
            warranty_years: warranty_years,
            warranty_months: warranty_months
          )
        }
        form_headers = headers.except('Content-Type', 'CONTENT_TYPE')
        post "/itil/products/#{product_id}/add_vendor.js", params: params, headers: form_headers
        !response.body.to_s.include?('"failure":true')
      end
    end
  end
end
