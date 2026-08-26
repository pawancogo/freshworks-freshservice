# frozen_string_literal: true

require_relative '../base_api_helper'

# Purchase Order API Helper
#
# Provides helper methods for purchase order private API operations
# used in request specs (type: :request). Wraps CRUD, approval,
# receive, status, and search endpoints for the Freshservice private
# purchase order API.
#
# API Base Path: /api/_/purchase_orders
#
# Endpoints covered (from freshservice-private.yaml + pom routes):
#   POST   /api/_/purchase_orders                                          — Create Purchase Order
#   GET    /api/_/purchase_orders                                          — List Purchase Orders
#   GET    /api/_/purchase_orders/:id                                      — View Purchase Order
#   PUT    /api/_/purchase_orders/:id                                      — Update Purchase Order
#   DELETE /api/_/purchase_orders/:id                                      — Delete Purchase Order
#   GET    /api/_/purchase_orders/search_po                                — Search Purchase Orders
#   POST   /api/_/purchase_orders/status                                   — Bulk Status Change
#   PATCH  /api/_/purchase_orders/:id/send_for_approval                    — Send for Approval
#   GET    /api/_/purchase_orders/:id/approvals                            — List Approvals
#   PATCH  /api/_/purchase_orders/:id/resend_approval/:approvals_id        — Resend Approval
#   PATCH  /api/_/purchase_orders/:id/cancel_approval/:approvals_id        — Cancel Approval
#   PATCH  /api/_/purchase_orders/:id/receive                              — Receive Items
#   GET    /api/_/purchase_orders/:id/products                             — List Products
#   GET    /api/_/purchase_orders/:id/assets_summary                       — Assets Summary
#   GET    /api/_/purchase_orders/:id/inventory_summary                    — Inventory Summary
#   PUT    /api/_/purchase_orders/:id/move_workspace                       — Move Workspace
#   GET    /api/_/purchase_order_fields                                    — List PO Fields
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Purchase Order API', type: :request do
#     include Integration::Core::PurchaseOrderApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists purchase orders' do
#       response_data = list_purchase_orders(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['purchase_orders']).to be_an(Array)
#     end
#   end

module Integration
  module Core
    module PurchaseOrderApiHelper
      include Integration::BaseApiHelper

      PURCHASE_ORDERS_PATH = '/api/_/purchase_orders'
      PURCHASE_ORDER_FIELDS_PATH = '/api/_/purchase_order_fields'

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new purchase order via the private API.
      #
      # Required params: name, vendor_id, po_number, billing_same_as_shipping,
      #   shipping_address, currency_code
      #
      # @param name [String] Name of the purchase order (required, 1-255 chars)
      # @param vendor_id [Integer] Vendor ID (required)
      # @param po_number [String] Purchase order number (required, format: PO-N)
      # @param billing_same_as_shipping [Boolean] Whether billing matches shipping (required)
      # @param shipping_address [String] Shipping address (required)
      # @param currency_code [String] ISO currency code (required, e.g. 'USD')
      # @param description [String, nil] Description
      # @param expected_delivery_date [String, nil] Expected delivery date (date string)
      # @param billing_address [String, nil] Billing address (required when billing_same_as_shipping is false)
      # @param discount_percentage [Float, nil] Discount percentage (0-100)
      # @param tax_percentage [Float, nil] Tax percentage
      # @param shipping_cost [Float, nil] Shipping cost
      # @param conversion_rate [Float, nil] Currency conversion rate
      #   (required when currency differs from account default)
      # @param department_id [Integer, nil] Department ID
      # @param workspace_id [Integer, nil] Workspace ID
      # @param purchase_items [Array<Hash>, nil] Line items, each with:
      #   item_name, description, cost, quantity, item_type, tax_percentage, item_id
      # @param custom_fields [Hash, nil] Custom fields
      # @param vendor_details [String, nil] Vendor details
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_purchase_order(name:, vendor_id:, po_number:, billing_same_as_shipping:,
                                shipping_address:, currency_code:, description: nil,
                                expected_delivery_date: nil, billing_address: nil,
                                discount_percentage: nil, tax_percentage: nil,
                                shipping_cost: nil, conversion_rate: nil,
                                department_id: nil, workspace_id: nil,
                                purchase_items: nil, custom_fields: nil,
                                vendor_details: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          vendor_id: vendor_id,
          po_number: po_number,
          billing_same_as_shipping: billing_same_as_shipping,
          shipping_address: shipping_address,
          currency_code: currency_code,
          description: description,
          expected_delivery_date: expected_delivery_date,
          billing_address: billing_address,
          discount_percentage: discount_percentage,
          tax_percentage: tax_percentage,
          shipping_cost: shipping_cost,
          conversion_rate: conversion_rate,
          department_id: department_id,
          workspace_id: workspace_id,
          purchase_items: purchase_items,
          custom_fields: custom_fields,
          vendor_details: vendor_details
        ).merge(extra_params)

        post PURCHASE_ORDERS_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # LIST
      # ──────────────────────────────────────────────

      # List purchase orders with optional pagination, ordering and filtering.
      #
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param order_by [String, nil] Order by field
      #   (id, name, po_number, created_at, status, total_cost, expected_delivery_date)
      # @param order_type [String, nil] Order direction (asc, desc)
      # @param filter [String, nil] JSON filter string or 'all'
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_purchase_orders(page: nil, per_page: nil, order_by: nil, order_type: nil,
                               filter: nil, headers: {})
        query_params = compact_params(
          page: page, per_page: per_page,
          order_by: order_by, order_type: order_type,
          filter: filter
        )

        get PURCHASE_ORDERS_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # VIEW
      # ──────────────────────────────────────────────

      # Retrieve a single purchase order by display ID.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_purchase_order(id:, headers: {})
        get "#{PURCHASE_ORDERS_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (full replacement)
      # ──────────────────────────────────────────────

      # Update an existing purchase order via PUT.
      #
      # @param id [Integer] Display ID of the purchase order to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Purchase order attributes to set
      # @return [Hash, nil] Parsed JSON response body
      def update_purchase_order(id:, headers: {}, **attrs)
        put "#{PURCHASE_ORDERS_PATH}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete a purchase order by display ID.
      #
      # @param id [Integer] Display ID of the purchase order to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_purchase_order(id:, headers: {})
        delete "#{PURCHASE_ORDERS_PATH}/#{id}", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # SEARCH
      # ──────────────────────────────────────────────

      # Search purchase orders by name.
      #
      # @param query [String] Search query string
      # @param page [Integer, nil] Page number
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def search_purchase_orders(query:, page: nil, headers: {})
        query_params = compact_params(v: query, page: page)

        get "#{PURCHASE_ORDERS_PATH}/search_po", params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # BULK STATUS CHANGE
      # ──────────────────────────────────────────────

      # Update status for one or more purchase orders.
      #
      # @param ids [Array<Integer>] Display IDs of purchase orders to update
      # @param status [String] Target status (open, approved, cancelled, closed, ordered,
      #   partially_received, pending_approval, received, rejected)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def bulk_update_purchase_order_status(ids:, status:, headers: {})
        params = { purchase_orders: { ids: ids, status: status } }

        post "#{PURCHASE_ORDERS_PATH}/status", params: params.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # APPROVALS
      # ──────────────────────────────────────────────

      # Send a purchase order for approval.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param approvers_ids [Array<Integer>] User IDs of approvers
      # @param approval_type [Integer] Approval type (1=all, 2=any, 3=majority)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def send_purchase_order_for_approval(id:, approvers_ids:, approval_type:, headers: {})
        params = { approvers_ids: approvers_ids, approval_type: approval_type }

        patch "#{PURCHASE_ORDERS_PATH}/#{id}/send_for_approval", params: params.to_json, headers: headers
        parse_response_body
      end

      # List approvals for a purchase order.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_purchase_order_approvals(id:, headers: {})
        get "#{PURCHASE_ORDERS_PATH}/#{id}/approvals", headers: headers
        parse_response_body
      end

      # Resend an approval request.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param approvals_id [Integer] ID of the approval to resend
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def resend_purchase_order_approval(id:, approvals_id:, headers: {})
        patch "#{PURCHASE_ORDERS_PATH}/#{id}/resend_approval/#{approvals_id}", headers: headers
        parse_response_body
      end

      # Cancel an approval request.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param approvals_id [Integer] ID of the approval to cancel
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def cancel_purchase_order_approval(id:, approvals_id:, headers: {})
        patch "#{PURCHASE_ORDERS_PATH}/#{id}/cancel_approval/#{approvals_id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # RECEIVE
      # ──────────────────────────────────────────────

      # Receive line items for a purchase order.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param purchase_items [Array<Hash>] Items to receive, each with:
      #   line_item_id [Integer] — ID of the line item
      #   received [Integer] — quantity received
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def receive_purchase_order_items(id:, purchase_items:, headers: {})
        params = { purchase_items: purchase_items }

        patch "#{PURCHASE_ORDERS_PATH}/#{id}/receive", params: params.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # PRODUCTS / SUMMARIES
      # ──────────────────────────────────────────────

      # List products for a purchase order (items eligible for inventory).
      #
      # @param id [Integer] Display ID of the purchase order
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_purchase_order_products(id:, headers: {})
        get "#{PURCHASE_ORDERS_PATH}/#{id}/products", headers: headers
        parse_response_body
      end

      # Get assets summary for a purchase order.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_purchase_order_assets_summary(id:, headers: {})
        get "#{PURCHASE_ORDERS_PATH}/#{id}/assets_summary", headers: headers
        parse_response_body
      end

      # Get inventory summary for a purchase order.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_purchase_order_inventory_summary(id:, headers: {})
        get "#{PURCHASE_ORDERS_PATH}/#{id}/inventory_summary", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # MOVE WORKSPACE
      # ──────────────────────────────────────────────

      # Move a purchase order to a different workspace.
      #
      # @param id [Integer] Display ID of the purchase order
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Move parameters (workspace_id, etc.)
      # @return [Hash, nil] Parsed JSON response body
      def move_purchase_order_workspace(id:, headers: {}, **attrs)
        put "#{PURCHASE_ORDERS_PATH}/#{id}/move_workspace", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # PURCHASE ORDER FIELDS
      # ──────────────────────────────────────────────

      # List all purchase order fields (default and custom).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_purchase_order_fields(headers: {})
        get PURCHASE_ORDER_FIELDS_PATH, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONVENIENCE / FACTORY METHODS
      # ──────────────────────────────────────────────

      # Build default purchase order attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # Requires a valid vendor_id to be passed — there is no sensible default.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Purchase order attributes hash
      def default_purchase_order_attrs(**overrides)
        hex = SecureRandom.hex(4)
        {
          name: "Purchase Order #{hex}",
          po_number: "PO-#{rand(10_000..99_999)}",
          billing_same_as_shipping: true,
          shipping_address: '123 Test Street, Test City',
          currency_code: 'USD',
          conversion_rate: 1,
          purchase_items: [
            {
              item_name: "Test Item #{hex}",
              description: 'Auto-generated line item for integration testing',
              cost: 100.0,
              quantity: 1,
              item_type: 1,
              tax_percentage: 0
            }
          ]
        }.merge(overrides)
      end

      # Create a purchase order and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # A valid vendor_id MUST be supplied (either directly or via overrides).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Purchase order attributes (defaults are provided)
      # @return [Hash] The created purchase order hash from the response
      # @raise [RuntimeError] If the creation request does not return 200/201
      def create_purchase_order!(headers:, **attrs)
        merged = default_purchase_order_attrs(**attrs)
        create_purchase_order(
          name: merged.delete(:name),
          vendor_id: merged.delete(:vendor_id),
          po_number: merged.delete(:po_number),
          billing_same_as_shipping: merged.delete(:billing_same_as_shipping),
          shipping_address: merged.delete(:shipping_address),
          currency_code: merged.delete(:currency_code),
          headers: headers,
          **merged
        )
        parse_response_body!(expected_statuses: [200, 201], resource_name: 'purchase order')&.dig('purchase_order')
      end
    end
  end
end
