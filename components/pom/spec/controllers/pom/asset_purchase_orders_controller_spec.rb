require_relative '../../spec_helper'

module Pom
  RSpec.describe AssetPurchaseOrdersController, type: :controller, v2_controller: true do
    routes { Pom::Engine.routes }
    before do
      setup
      @account.add_features(["purchase_order"])
      ci_type_id = @account.ci_types.laptop.id
      @product = factory_bot_product_instance(ci_type_id)
      @vendor = factory_bot_vendor_instance
      @po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      @po_form.save!
    end
    def request_params
      { :version => "v2", :format => :json }
    end
    it("create assoc with invalid asset id") do
      @asset = factory_bot_asset_instance
      @po1 = factory_bot_purchase_order_instance(@product, @vendor)
      @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      array_of_po_ids = [@po1.display_id]
      request_params = { :asset_id => (@asset.display_id + 1), :purchase_order_ids => array_of_po_ids }
      post(:create, construct_params(request_params))
      assert_response(404)
      cleanup
    end
    def cleanup
      @asset&.delete
      @po1&.delete
      @po2&.delete
    end
    after do
      @product&.delete
      @vendor&.delete
      @po_form&.destroy!
    end
  end
end
