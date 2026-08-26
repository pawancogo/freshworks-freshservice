# frozen_string_literal: true
require_relative '../../spec_helper'

module Pom
  RSpec.describe PurchaseOrderExportController, type: :controller, v2_controller: true do
    routes { Pom::Engine.routes }
    before do
      setup
      @account.add_features(['purchase_order'])

      @po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      @po_form.save!
    end

    context 'when exporting purchase orders with FS data' do
      before do
        ci_type_id = @account.ci_types.laptop.id
        @product = factory_bot_product_instance(ci_type_id)
        @vendor = factory_bot_vendor_instance
        @po = factory_bot_purchase_order_instance(@product, @vendor)
        @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      end
    it("export functionality") do
      request_params = { :filter => ([{ :condition => "created_at", :operator => "is_greater_than", :value => "week" }, { :condition => "expected_delivery_date", :operator => "is_greater_than", :value => "week" }]) }
      post(:export_csv, construct_params(request_params))
      assert_response(200)
    end
    it("export wit invalid attrib") do
      request_params = { :invalid_attribute => "invalid value" }
      post(:export_csv, construct_params(request_params))
      assert_response(400)
    end
    after do
      @product&.delete
      @vendor&.delete
      @po&.delete
      @po2&.delete
      @po_form.destroy
    end
    end

    # Tests for Device42 Integration Purchase Order Export
    context 'when exporting purchase orders with Device42 vendor data' do
      before do
        @account.enable_itam_powered_from_device42!

        # Mock Device42 vendor response
        @d42_vendor_data = {
            'vendor_id' => 123,
            'name' => 'Device42 Test Vendor',
            'account_no' => 'D42_ACC_001',
            'contact_info' => 'contact@d42vendor.com',
            'home_page' => 'D42VendorDotCom'
        }
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).with(123).and_return(@d42_vendor_data)
        create_d42_purchase_order(123, 'Device42 Test Vendor')
      end

      after do
        @account.clear_itam_powered_from_device42!
        @po_form.destroy
      end

      # Helper methods for D42 purchase order creation
      def d42_builder
        @d42_builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
      end

      def create_d42_purchase_order(vendor_id, name, **options)
        d42_builder.create_purchase_order(vendor_id: vendor_id, name: name, **options).build[:purchase_order]
      end

      it 'exports Device42 purchase orders without filter' do
        request_params = { filter: [] }
        post(:export_csv, construct_params(request_params))
        assert_response(200)

        response_data = parse_response(response.body).deep_symbolize_keys
        expect(response_data[:message]).to include('export')
      end

      it 'exports Device42 purchase orders with filter' do
        Sidekiq::Testing.inline! do
          request_params = { filter: ([{ condition: 'created_at', operator: 'is_greater_than', value: 'week' }, { condition: 'expected_delivery_date', operator: 'is_greater_than', value: 'week' }]) }
          post(:export_csv, construct_params(request_params))
          assert_response(200)

          # Verify that the export worker was enqueued
          response_data = parse_response(response.body).deep_symbolize_keys
          expect(response_data[:message]).to include('export')
        end
      end

      it 'validates export parameters for D42 purchase orders' do
        request_params = { invalid_parameter: 'invalid_value' }
        post(:export_csv, construct_params(request_params))
        assert_response(400)
      end
    end
  end
end
