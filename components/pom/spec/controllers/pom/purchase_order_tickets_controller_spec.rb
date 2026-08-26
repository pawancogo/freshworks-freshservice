require_relative '../../spec_helper'

module Pom
  RSpec.describe PurchaseOrderTicketsController, type: :controller, v2_controller: true do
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
    it("create association with ticket") do
      Sidekiq::Testing.inline! do
        @po = factory_bot_purchase_order_instance(@product, @vendor, 25)
        @service_request1 = factory_bot_service_request_instance
        @service_request2 = factory_bot_service_request_instance
        array_of_sr_ids = [@service_request1.display_id, @service_request2.display_id]
        request_params = { :purchase_order_id => @po.display_id, :ticket_ids => array_of_sr_ids }
        post(:create, construct_params(request_params))
        assert_response(201)
      end
      cleanup
    end
    it("create assoc with invalid ticket id") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @service_request1 = factory_bot_service_request_instance
      array_of_sr_ids = [(@service_request1.display_id + 1)]
      request_params = { :purchase_order_id => @po.display_id, :ticket_ids => array_of_sr_ids }
      post(:create, construct_params(request_params))
      assert_response(400)
      cleanup
    end

    it('should fail to create association with incident type of ticket') do
      Sidekiq::Testing.inline! do
        @po = factory_bot_purchase_order_instance(@product, @vendor, 25)
        @incident = factory_bot_incident_instance
        request_params = { purchase_order_id: @po.display_id, ticket_ids: [ @incident.display_id ]}
        post(:create, construct_params(request_params))
        response_data = parse_response(response.body).deep_symbolize_keys
        assert_response(400)
        expect('Incidents are not allowed to be associated with Purchase Orders').to(eq(response_data[:errors][0][:message]))
      end
      cleanup
    end

    it("create assoc with invalid po id") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @service_request1 = factory_bot_service_request_instance
      array_of_sr_ids = [@service_request1.display_id]
      request_params = { :purchase_order_id => (@po.display_id + 1), :ticket_ids => array_of_sr_ids }
      post(:create, construct_params(request_params))
      assert_response(404)
      cleanup
    end
    it("destroy association with invalid po or ticket") do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @service_request1 = factory_bot_service_request_instance
      request_params = { :purchase_order_id => (@po.display_id + 1), :ticket_ids => @service_request1.display_id.to_s }
      delete(:destroy, construct_params(request_params))
      assert_response(404)
      request_params = { :purchase_order_id => @po.display_id, :ticket_ids => (@service_request1.display_id + 1).to_s }
      delete(:destroy, construct_params(request_params))
      assert_response(204)
      cleanup
    end

    describe 'workspace privilege validation' do
      before(:each) do
        secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
        Workspace.primary_workspace.make_current
        @po = factory_bot_purchase_order_instance(@product, @vendor, 20,  { workspace_id: secondary_workspace.display_id })
        @service_request1 = factory_bot_service_request_instance
        @service_request2 = factory_bot_service_request_instance
      end
      context 'when agent without necessary privilege on a workspace tries to associate SR in a purchase order from that workspace' do
        it('should return 403 and not allow the agent to associate') do

          array_of_sr_ids = [@service_request1.display_id, @service_request2.display_id]
          request_params = { purchase_order_id: @po.display_id, ticket_ids: array_of_sr_ids }

          post(:create, params: construct_params(request_params)[:params])

          assert_response(403)
          cleanup
        end
      end

      context 'when agent without necessary privilege on a workspace tries to get associations of a purchase order from that workspace' do
        it('should return 403 and not allow the agent to get the associations') do
          factory_bot_purchase_order_association_instance([@po], [@service_request1, @service_request2], 1)

          get(:index, params: controller_params(purchase_order_id: @po.display_id)[:params])

          assert_response(403)
          cleanup
        end
      end

      context 'when agent without necessary privilege on a workspace tries to dissociate SR in a purchase order from that workspace' do
        it('should return 403 and not allow the agent to dissociate') do
          factory_bot_purchase_order_association_instance([@po], [@service_request1, @service_request2], 1)
          request_params = { purchase_order_id: @po.display_id, ticket_ids: ((@service_request1.display_id.to_s + ',') + @service_request2.display_id.to_s) }

          delete(:destroy, params: construct_params(request_params)[:params])

          assert_response(403)
          cleanup
        end
      end
    end

    it('should return 400 when type is invalid') do
      @po = factory_bot_purchase_order_instance(@product, @vendor)
      @service_request1 = factory_bot_service_request_instance
      @service_request2 = factory_bot_service_request_instance
      factory_bot_purchase_order_association_instance([@po], [@service_request1, @service_request2], 1)
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)

      get(:index, params: controller_params(purchase_order_id: @po.display_id, type: 'xyz')[:params])

      assert_response(400)
      match_json([bad_request_error_pattern(:type, "It should be one of these values: 'archived,active'", code: :invalid_value)])
      cleanup
    end

    def cleanup
      @po&.delete
      @service_request1&.delete
      @service_request2&.delete
    end
    after do
      @product&.delete
      @vendor&.delete
    end
  end
end
