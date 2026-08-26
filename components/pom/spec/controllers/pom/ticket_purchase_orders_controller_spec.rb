require_relative '../../spec_helper'

module Pom
  RSpec.describe TicketPurchaseOrdersController, type: :controller, v2_controller: true do
    include ControllerTestHelper
    include Pom::PurchaseOrderHelper
    include WorkspacesHelper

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
    it("create ticket association with po") do
      @service_request = factory_bot_service_request_instance
      @po1 = factory_bot_purchase_order_instance(@product, @vendor)
      @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      array_of_po_ids = [@po1.display_id, @po2.display_id]
      request_params = { :ticket_id => @service_request.display_id, :purchase_order_ids => array_of_po_ids }
      post(:create, construct_params(request_params))
      assert_response(201)
      cleanup
    end

    describe 'association of purchase order to a ticket assigned to groups' do
      before(:each) do
        test_role = Role.find_by(name: 'IT Agent')
        ws_info = {
          workspace_info: [
            {
              workspace_id: Workspace.primary_workspace_display_id,
              observer_of: [],
              member_of: [@account.groups.first.id],
              roles: [
                {
                  role_id: test_role.id,
                  scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'],
                  group_id: @account.groups.first.id
                }
              ]
            }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        login_as(agent)
        @service_request = factory_bot_service_request_instance
        @service_request.group_id = @account.groups.first.id
        @service_request.save!
        @po1 = factory_bot_purchase_order_instance(@product, @vendor)
        @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      end

      context 'when agent tries to associate purchase order to a ticket assigned to an unprivileged group' do
        it('should return 403 and not allow the association') do
          @service_request.group_id = @account.groups.second.id
          @service_request.save!
          request_params = { ticket_id: @service_request.display_id, purchase_order_ids: [@po1.display_id, @po2.display_id] }

          post(:create, params: construct_params(request_params)[:params])

          assert_response(403)
          cleanup
        end
      end

      context 'when agent tries to associate purchase order to an unprivileged workspace' do
        it('should not allow to associate purchase order to service request for unprivileged workspace') do
          secondary_workspace = create_workspace
          service_request = factory_bot_service_request_instance
          po = factory_bot_purchase_order_instance(@product, @vendor, 20,  { workspace_id: secondary_workspace.display_id })
          request_params = { ticket_id: service_request.display_id, purchase_order_ids: [po.display_id] }

          post(:create, params: construct_params(request_params)[:params])

          assert_response(403)
          cleanup
        end

        it('does not associate purchase orders to a service request without access to purchase orders') do
          secondary_workspace = create_workspace
          service_request = factory_bot_service_request_instance
          po = factory_bot_purchase_order_instance(@product, @vendor, 20,  { workspace_id: secondary_workspace.display_id })
          request_params = { ticket_id: service_request.display_id, purchase_order_ids: [po.display_id,  @po1.display_id] }

          post(:create, params: construct_params(request_params)[:params])

          assert_response(403)
          cleanup
        end
      end

      context 'when agent tries to associate purchase order to a ticket assigned to a privileged group' do
        it('should successfully associate the purchase order') do
          request_params = { ticket_id: @service_request.display_id, purchase_order_ids: [@po1.display_id, @po2.display_id] }

          post(:create, params: construct_params(request_params)[:params])

          assert_response(201)
          cleanup
        end
      end
    end

    it("destroy ticket association with pos") do
      @service_request = factory_bot_service_request_instance
      @po1 = factory_bot_purchase_order_instance(@product, @vendor)
      @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      factory_bot_purchase_order_association_instance([@po1, @po2], [@service_request], 1)
      request_params = { :ticket_id => @service_request.display_id, :purchase_order_ids => ((@po1.display_id.to_s + ",") + @po2.display_id.to_s) }
      delete(:destroy, construct_params(request_params))
      assert_response(204)
      cleanup
    end
    it("create ticket assoc with invalid po id") do
      @service_request = factory_bot_service_request_instance
      @po1 = factory_bot_purchase_order_instance(@product, @vendor)
      array_of_po_ids = [(@po1.display_id + 1)]
      request_params = { :ticket_id => @service_request.display_id, :purchase_order_ids => array_of_po_ids }
      post(:create, construct_params(request_params))
      assert_response(400)
      cleanup
    end
    it("create assoc with invalid sr id") do
      @service_request = factory_bot_service_request_instance
      @po1 = factory_bot_purchase_order_instance(@product, @vendor)
      @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      array_of_po_ids = [@po1.display_id]
      request_params = { :ticket_id => (@service_request.display_id + 1), :purchase_order_ids => array_of_po_ids }
      post(:create, construct_params(request_params))
      assert_response(404)
      cleanup
    end
    it("destroy association with invalid ticket or po") do
      @service_request = factory_bot_service_request_instance
      @po1 = factory_bot_purchase_order_instance(@product, @vendor)
      @po2 = factory_bot_purchase_order_instance(@product, @vendor)
      request_params = { :ticket_id => (@service_request.display_id + 1), :purchase_order_ids => @po1.display_id.to_s }
      delete(:destroy, construct_params(request_params))
      assert_response(404)
      request_params = { :ticket_id => @service_request.display_id, :purchase_order_ids => (@po1.display_id + 1).to_s }
      delete(:destroy, construct_params(request_params))
      assert_response(204)
      cleanup
    end
    it("unassociated pos response omitting associated pos") do
      begin
        stub_private_api
        resp_ids = []
        3.times { create_purchase_order }
        pos = Pom::PurchaseOrder.all
        sr = factory_bot_service_request_instance
        factory_bot_purchase_order_association_instance([pos.last], [sr], 1)
        get(:unassociated_pos, controller_params(:page => 1, :per_page => 30, :id => sr.display_id))
        assert_response(200)
        parsed_response = JSON.parse(@response.body)
        parsed_response["purchase_orders"].each { |po| (resp_ids << po["id"]) }
        expect(resp_ids).not_to include(pos.last.display_id)
      ensure
        (stub_public_api
        pos.destroy_all
        sr.destroy)
      end
    end
    it("unassociated pos response when ticket id in params is not present in account") do
      begin
        (stub_private_api
        get(:unassociated_pos, controller_params(:page => 1, :per_page => 30, :id => "1000000"))
        assert_response(404))
      ensure
        stub_public_api
      end
    end
    def cleanup
      @service_request&.delete
      @po1&.delete
      @po2&.delete
    end
    after do
      @product&.delete
      @vendor&.delete
      @po_form.destroy!
    end
  end
end
