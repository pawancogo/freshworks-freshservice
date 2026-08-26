require_relative '../../spec_helper'

module Pom
  RSpec.describe PurchaseOrderAssetsController, type: :controller, v2_controller: true do
    include WorkspacesHelper

    routes { Pom::Engine.routes }
    before do
      setup
      Pom::PurchaseOrder.destroy_all
      @account.purchase_order_form&.destroy!
      @account.reload
      @account.remove_features(["purchase_order"])
      @account.add_features(["purchase_order"])
      ci_type_id = @account.ci_types.laptop.id
      @product = factory_bot_product_instance(ci_type_id)
      @vendor = factory_bot_vendor_instance
    end
    def request_params
      { :version => "v2", :format => :json }
    end
    it("create association with asset") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @asset1 = factory_bot_asset_instance
      @asset2 = factory_bot_asset_instance
      request_params = { :purchase_order_id => @po.display_id, :asset_ids => ([@asset1.display_id, @asset2.display_id]) }
      post(:create, construct_params(request_params))
      assert_response(201)
      cleanup
    end
    it("create assoc with invalid asset id") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @asset1 = factory_bot_asset_instance
      array_of_asset_ids = [(@asset1.display_id + 1)]
      request_params = { :purchase_order_id => @po.display_id, :asset_ids => array_of_asset_ids }
      post(:create, construct_params(request_params))
      assert_response(400)
      cleanup
    end
    it("create assoc with invalid po id") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @asset1 = factory_bot_asset_instance
      array_of_asset_ids = [@asset1.display_id]
      request_params = { :purchase_order_id => (@po.display_id + 1), :asset_ids => array_of_asset_ids }
      post(:create, construct_params(request_params))
      assert_response(404)
      cleanup
    end
    it("destroy association with invalid po or asset") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @asset1 = factory_bot_asset_instance
      request_params = { :purchase_order_id => (@po.display_id + 1), :asset_ids => @asset1.display_id.to_s }
      delete(:destroy, construct_params(request_params))
      assert_response(404)
      request_params = { :purchase_order_id => @po.display_id, :asset_ids => (@asset1.display_id + 1).to_s }
      delete(:destroy, construct_params(request_params))
      assert_response(204)
      cleanup
    end

    describe 'workspace privilege validation' do
      context 'when agent without necessary privilege on a workspace tries to associate asset in a purchase order from that workspace' do
        it('should return 403 and not allow the agent to associate') do
          secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
          Workspace.primary_workspace.make_current
          @po = factory_bot_purchase_order_instance(@product, @vendor, 20,  { workspace_id: secondary_workspace.display_id })
          @asset1 = factory_bot_asset_instance
          @asset2 = factory_bot_asset_instance
          array_of_asset_ids = [@asset1.display_id, @asset2.display_id]
          request_params = { purchase_order_id: @po.display_id, asset_ids: array_of_asset_ids }

          post(:create, params: construct_params(request_params)[:params])

          assert_response(403)
          cleanup
        end
      end

      context 'when agent without necessary privilege on a workspace tries to get associations of a purchase order from that workspace' do
        it('should return 403 and not allow the agent to get the associations') do
          secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
          Workspace.primary_workspace.make_current
          @po = factory_bot_purchase_order_instance(@product, @vendor, 20,  { workspace_id: secondary_workspace.display_id })
          @asset1 = factory_bot_asset_instance
          @asset2 = factory_bot_asset_instance
          factory_bot_purchase_order_association_instance([@po], [@asset1, @asset2], 3)

          get(:index, params: controller_params(purchase_order_id: @po.display_id)[:params])

          assert_response(403)
          cleanup
        end
      end

      context 'when agent without necessary privilege on a workspace tries to dissociate asset in a purchase order from that workspace' do
        it('should return 403 and not allow the agent to dissociate') do
          secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
          Workspace.primary_workspace.make_current
          @po = factory_bot_purchase_order_instance(@product, @vendor, 20,  { workspace_id: secondary_workspace.display_id })
          @asset1 = factory_bot_asset_instance
          @asset2 = factory_bot_asset_instance
          factory_bot_purchase_order_association_instance([@po], [@asset1, @asset2], 3)
          request_params = { purchase_order_id: @po.display_id, asset_ids: ((@asset1.display_id.to_s + ',') + @asset2.display_id.to_s) }

          delete(:destroy, construct_params(request_params))

          assert_response(403)
          cleanup
        end
      end
    end

    def cleanup
      @po&.delete
      @asset1&.delete
      @asset2&.delete
    end
    after do
      @product&.delete
      @vendor&.delete
    end
  end
end
